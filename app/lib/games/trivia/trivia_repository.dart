import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errores/errores.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/offline/preguntas_guardadas.dart';
import '../../core/servidor/red.dart';
import '../../core/ui/game_dialog.dart';

/// Una pregunta tal como llega del servidor: SIN la respuesta correcta.
class TriviaQuestion {
  const TriviaQuestion({
    required this.id,
    required this.question,
    required this.options,
    this.reference,
    this.format = 'opciones',
  });

  final int id;
  final String question;
  final List<String> options;
  final String? reference;

  /// `opciones`, `verdadero_falso`, `completar` o `quien_dijo`.
  final String format;

  factory TriviaQuestion.fromJson(Map<String, dynamic> json) => TriviaQuestion(
    id: (json['id'] as num).toInt(),
    question: json['question'] as String,
    options: (json['options'] as List).cast<String>(),
    reference: json['reference'] as String?,
    format: (json['format'] as String?) ?? 'opciones',
  );
}

/// Resultado de responder: lo decide y lo calcula el servidor.
class TriviaAnswer {
  const TriviaAnswer({
    required this.correct,
    required this.correctIndex,
    required this.stepsAwarded,
    this.espigasAwarded = 0,
    this.streak = 0,
    this.totals = const {},
    this.explanation,
    this.reference,
    this.sinConexion = false,
    this.repaso = false,
    this.aviso,
  });

  /// Se corrigió en el teléfono (sin internet): los premios se suman cuando
  /// el servidor la vuelve a corregir al volver la conexión.
  final bool sinConexion;

  /// Pregunta de repaso (ya jugada, sin internet): no da premios.
  final bool repaso;

  /// Aviso para mostrar después (quedan pocas guardadas, o ya no quedan).
  final String? aviso;

  final bool correct;
  final int correctIndex;

  /// Pasos (experiencia) ganados con esta respuesta.
  final int stepsAwarded;

  /// Espigas (comida) ganadas con esta respuesta.
  final int espigasAwarded;

  /// Aciertos seguidos.
  final int streak;

  /// Totales del jugador después de responder (`steps`, `espigas`, `talentos`).
  final Map<String, dynamic> totals;
  final String? explanation;
  final String? reference;

  factory TriviaAnswer.fromJson(Map<String, dynamic> json) => TriviaAnswer(
    correct: json['correct'] == true,
    correctIndex: (json['correct_index'] as num).toInt(),
    stepsAwarded: (json['steps_awarded'] as num?)?.toInt() ?? 0,
    espigasAwarded: (json['espigas_awarded'] as num?)?.toInt() ?? 0,
    streak: (json['streak'] as num?)?.toInt() ?? 0,
    totals: {
      for (final k in const [
        'steps',
        'espigas',
        'talentos',
        'lamps',
        'next_lamp_in',
      ])
        if (json[k] != null) k: json[k],
    },
    explanation: json['explanation'] as String?,
    reference: json['reference'] as String?,
  );
}

/// Habla con las funciones `get_trivia_round` y `answer_trivia` del servidor.
/// Con internet, la app nunca ve las respuestas antes de contestar ni puede
/// darse Pasos. Sin internet (o si se corta en medio), sigue con las
/// preguntas guardadas en el teléfono ([PreguntasGuardadas]): corrige ahí y
/// anota la respuesta con [alAnotar] para que el servidor la vuelva a
/// corregir y pague al volver la conexión.
class TriviaRepository {
  TriviaRepository(this._client, {this.alAnotar, this.sinConexion});

  final SupabaseClient _client;

  /// Anota una respuesta corregida sin conexión (pregunta, opción).
  final void Function(int pregunta, int opcion)? alAnotar;

  /// ¿La app está sin conexión (o con señal mala)? Entonces ni se consulta
  /// al servidor: se juega directo con lo del teléfono.
  final bool Function()? sinConexion;

  bool get _sinConexion => sinConexion?.call() ?? false;

  /// Valor que se manda cuando se acabó el tiempo.
  static const timeoutChoice = -1;

  /// Cuánto se espera al servidor antes de seguir sin conexión.
  static Duration get espera => Red.instancia.espera;

  /// Preguntas de esta partida que vinieron del teléfono.
  final _locales = <int>{};

  static TriviaQuestion _comoPregunta(PreguntaGuardada p) => TriviaQuestion(
    id: p.id,
    question: p.pregunta,
    options: p.opciones,
    reference: p.referencia,
    format: p.formato,
  );

  /// [n] preguntas del teléfono (para seguir si se cortó internet). Sin
  /// nuevas, de repaso (ya jugadas, sin premios).
  Future<List<TriviaQuestion>> preguntasDelTelefono(
    int n, {
    List<String>? books,
    List<String>? formats,
  }) async {
    final guardadas = PreguntasGuardadas.instancia;
    await guardadas.cargar();
    var ronda = guardadas.ronda(
      n,
      libros: books,
      formatos: formats,
      sin: _locales,
    );
    if (ronda.isEmpty) {
      ronda = guardadas.ronda(
        n,
        libros: books,
        formatos: formats,
        sin: _locales,
        repaso: true,
      );
    }
    _locales.addAll(ronda.map((p) => p.id));
    return [for (final p in ronda) _comoPregunta(p)];
  }

  /// Preguntas que el jugador no vio en los últimos 7 días. Con [books] se
  /// eligen de esos libros (paradas del mapa) y con [formats], de esos tipos.
  /// Si ya vio todas, la lista viene vacía. Sin internet, las del teléfono.
  Future<List<TriviaQuestion>> fetchRound({
    int size = 5,
    List<String>? books,
    List<String>? formats,
  }) async {
    // Primero lo guardado en el teléfono: no se espera a la red (que se
    // renueva por detrás). Solo sin preguntas nuevas guardadas se consulta
    // al servidor, salvo que se sepa sin conexión (ahí, a repasar).
    final guardadas = PreguntasGuardadas.instancia;
    await guardadas.cargar();
    if (_sinConexion || guardadas.cantidad > 0) {
      final locales = await preguntasDelTelefono(
        size,
        books: books,
        formats: formats,
      );
      if (locales.isNotEmpty) return locales;
    }
    try {
      final buenas = <TriviaQuestion>[];
      var descartadas = false;
      // En un mundo (con libros) se descarta lo que regala el libro y se pide
      // el cambio; una sola vez, y si el servidor insiste, se sigue con las
      // preguntas del teléfono.
      for (var intento = 0; intento < 2 && buenas.length < size; intento++) {
        final data = await _client
            .rpc(
              'get_trivia_round',
              params: {
                'round_size': size - buenas.length,
                'p_books': books,
                'p_formats': formats,
              },
            )
            .timeout(espera);
        final recibidas = (data as List)
            .map(
              (e) =>
                  TriviaQuestion.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList();
        final bien = [
          for (final q in recibidas)
            if ((books == null || !citaRegalaElLibro(q.reference, q.options)) &&
                !buenas.any((b) => b.id == q.id))
              q,
        ];
        buenas.addAll(bien);
        if (bien.length == recibidas.length) break;
        descartadas = true;
        Errores.anotar(
          StateError('El servidor mandó preguntas que regalan el libro'),
          StackTrace.current,
          'trivia_repository.regalo',
        );
      }
      if (buenas.isNotEmpty || !descartadas) return buenas;
      return await preguntasDelTelefono(size, books: books, formats: formats);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'trivia_repository.ronda');
      final locales = await preguntasDelTelefono(
        size,
        books: books,
        formats: formats,
      );
      if (locales.isEmpty) rethrow;
      return locales;
    }
  }

  /// Una pregunta de una categoría (para la ruleta). Sin internet, una del
  /// teléfono.
  Future<TriviaQuestion?> fetchQuestion(String category) async {
    final guardadas = PreguntasGuardadas.instancia;
    await guardadas.cargar();
    if (_sinConexion || guardadas.cantidad > 0) {
      final local = preguntaDelTelefono(category);
      if (local != null) return local;
    }
    try {
      final data = await _client
          .rpc('get_trivia_question', params: {'p_category': category})
          .timeout(espera);
      if (data == null) return null;
      return TriviaQuestion.fromJson(Map<String, dynamic>.from(data as Map));
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'trivia_repository.pregunta');
      return preguntaDelTelefono(category) ?? (throw fallo);
    }
  }

  /// Una pregunta guardada de esa categoría (null si no queda ninguna).
  TriviaQuestion? preguntaDelTelefono(String category) {
    final guardadas = PreguntasGuardadas.instancia;
    final p =
        guardadas.deCategoria(category) ??
        guardadas.deCategoria(category, repaso: true);
    if (p == null) return null;
    _locales.add(p.id);
    return _comoPregunta(p);
  }

  /// Corrige: con internet el servidor; sin internet (o si no contesta), el
  /// teléfono, si la pregunta está guardada. Si no está, falla y la
  /// pantalla sigue con preguntas del teléfono.
  Future<TriviaAnswer> answer(int questionId, int choice) async {
    if (_locales.contains(questionId)) return _corregirAca(questionId, choice);
    final Map<String, dynamic> data;
    try {
      data = Map<String, dynamic>.from(
        await _client
                .rpc(
                  'answer_trivia',
                  params: {'question_id': questionId, 'choice': choice},
                )
                .timeout(espera)
            as Map,
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'trivia_repository.responder');
      if (PreguntasGuardadas.instancia.porId(questionId) != null) {
        return _corregirAca(questionId, choice);
      }
      throw SinConexionTrivia(fallo);
    }
    if (data['ok'] != true) {
      throw TriviaRejected(data['reason'] as String? ?? 'error');
    }
    // Ya jugada: si estaba guardada, sale del lote.
    unawaited(PreguntasGuardadas.instancia.usar(questionId));
    return TriviaAnswer.fromJson(data);
  }

  Future<TriviaAnswer> _corregirAca(int questionId, int choice) async {
    final guardadas = PreguntasGuardadas.instancia;
    final p = guardadas.porId(questionId);
    if (p == null) throw StateError('Pregunta sin guardar: $questionId');
    // De repaso (ya jugada): se corrige; solo se anota (y paga como
    // repetida) si el servidor da premios al repaso.
    final yaVista = guardadas.esRepaso(questionId);
    final repaso = yaVista && !guardadas.repasoPremios;
    if (!repaso) alAnotar?.call(questionId, choice);
    if (!yaVista) await guardadas.usar(questionId);
    return TriviaAnswer(
      correct: choice == p.correcta,
      correctIndex: p.correcta,
      stepsAwarded: 0,
      explanation: p.explicacion,
      reference: p.referencia,
      sinConexion: true,
      repaso: repaso,
      aviso: yaVista ? null : guardadas.avisoParaDar(sinConexion: _sinConexion),
    );
  }
}

/// No hubo respuesta del servidor y esa pregunta no está guardada: la
/// pantalla sigue con preguntas del teléfono.
class SinConexionTrivia implements Exception {
  const SinConexionTrivia(this.causa);
  final Object causa;
  @override
  String toString() => 'SinConexionTrivia($causa)';
}

/// El servidor no aceptó la respuesta (por ejemplo, la partida venció).
class TriviaRejected implements Exception {
  const TriviaRejected(this.reason);
  final String reason;
  @override
  String toString() => 'TriviaRejected($reason)';
}

/// Aviso al seguir con preguntas guardadas porque se cortó internet.
String textoSeguimosSinConexion() => Interfaz.t(
  'trivia.sin_conexion.seguimos',
  'Se cortó la conexión. Seguimos con preguntas guardadas: tus premios se suman cuando vuelva internet.',
);

/// Sin internet y sin ninguna pregunta guardada (ni para repasar).
String textoSinPreguntasGuardadas() => Interfaz.t(
  'trivia.sin_conexion.sin_nada',
  'No hay preguntas guardadas en tu teléfono. Conéctate a internet para jugar.',
);

/// Debajo de una respuesta corregida sin conexión.
String textoPremioPendiente() => Interfaz.t(
  'trivia.sin_conexion.premio_pendiente',
  'Sin conexión: tus premios se suman cuando vuelva internet.',
);

/// Debajo de una respuesta de repaso.
String textoRepasoSinPremio() => Interfaz.t(
  'trivia.sin_conexion.repaso_sin_premio',
  'Modo repaso: esta pregunta no da premios.',
);

/// Cartel al entrar a Trivia o ¡A girar! en modo repaso.
Future<void> avisarModoRepaso(BuildContext context) => showGameDialog(
  context,
  title: Interfaz.t('trivia.sin_conexion.modo_repaso_titulo', 'Modo repaso'),
  message: textoModoRepaso(),
);
