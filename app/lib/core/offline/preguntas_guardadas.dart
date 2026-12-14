import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../errores/errores.dart';
import '../interfaz/interfaz.dart';
import 'cifra.dart';

/// Una pregunta guardada en el teléfono para jugar sin conexión (con su
/// respuesta). Solo la usan Trivia, ¡A girar! y las paradas cuando no hay
/// internet; los desafíos y la liga nunca.
class PreguntaGuardada {
  const PreguntaGuardada({
    required this.id,
    required this.pregunta,
    required this.opciones,
    required this.correcta,
    this.referencia,
    this.explicacion,
    this.categoria,
    this.formato = 'opciones',
    this.libro,
  });

  final int id;
  final String pregunta;
  final List<String> opciones;
  final int correcta;
  final String? referencia;
  final String? explicacion;
  final String? categoria;
  final String formato;
  final String? libro;

  /// La respuesta es el libro de la propia cita («¿De qué libro es esto?»
  /// con referencia «Génesis 3» y respuesta «Génesis»). En un mundo del mismo
  /// libro se acertaría sin leer, así que ahí no se usa (igual que en el
  /// servidor: _pregunta_se_regala).
  bool get regalaElLibro {
    if (correcta < 0 || correcta >= opciones.length) return false;
    return _citaEsDelLibro(referencia, opciones[correcta]);
  }

  /// Como la manda el servidor (trivia_lote) y como se guarda.
  factory PreguntaGuardada.desdeJson(Map<String, dynamic> j) =>
      PreguntaGuardada(
        id: (j['id'] as num).toInt(),
        pregunta: j['p'] as String,
        opciones: [for (final o in j['o'] as List) '$o'],
        correcta: (j['c'] as num).toInt(),
        referencia: j['r'] as String?,
        explicacion: j['e'] as String?,
        categoria: j['cat'] as String?,
        formato: (j['f'] as String?) ?? 'opciones',
        libro: j['l'] as String?,
      );

  Map<String, dynamic> aJson() => {
    'id': id,
    'p': pregunta,
    'o': opciones,
    'c': correcta,
    'r': ?referencia,
    'e': ?explicacion,
    'cat': ?categoria,
    'f': formato,
    'l': ?libro,
  };
}

/// El lote de preguntas sin conexión: no viene en el APK; se descarga del
/// servidor en segundo plano apenas hay internet (pesa muy poco), queda
/// cifrado en el teléfono y se renueva con cada conexión (las jugadas se
/// cambian por otras).
class PreguntasGuardadas {
  PreguntasGuardadas._();

  static final instancia = PreguntasGuardadas._();

  static const _archivo = 'preguntas.bin';

  /// Carpeta para las pruebas (en el teléfono: la de la app).
  static Directory? carpetaPrueba;

  List<PreguntaGuardada> _lote = const [];
  final _azar = math.Random();
  Future<void>? _carga;

  /// Edad del jugador (valor de la base: kids_3_6, adults...). El lote
  /// viene de esa edad; si cambia, se pide otro.
  String? edad;

  /// Las que quedan para jugar.
  int get cantidad => _lote.length;

  /// Ya jugadas (para el modo repaso): las últimas [_maxVistas].
  List<PreguntaGuardada> _vistas = const [];

  /// Cuántas se guardan para repasar.
  static const _maxVistas = 200;

  /// Cuántas se jugaron desde que se repusieron (las que hay que cambiar por
  /// otras nuevas apenas haya internet).
  int _jugadas = 0;

  /// Cuántas preguntas nuevas se tienen guardadas como máximo (lo manda el
  /// servidor con el lote).
  int tamano = 400;

  /// Cuándo se renovó por última vez.
  DateTime? _renovado;

  /// A partir de qué parte del lote jugada se avisa que quedan pocas
  /// (0.8 = 80 %; lo manda el servidor con el lote).
  double avisoPocas = 0.8;

  /// Cuántos mundos de la Aventura se guardan por delante del actual.
  int mundosAdelante = 2;

  /// Al terminarse las nuevas se puede repasar lo visto (si no, piden
  /// internet). Lo dice el servidor con el lote.
  bool repaso = true;

  /// Lo repasado se manda al servidor y paga como pregunta repetida.
  bool repasoPremios = false;

  /// Cada cuánto se cambia el lote aunque no se haya jugado.
  Duration renovarCada = const Duration(hours: 24);

  /// Avisos ya dados en esta sesión (no se repiten a cada pregunta).
  bool _avisoPocasDado = false;
  bool _avisoFinDado = false;

  /// Cuánto de lo guardado se jugó desde la última reposición (de 0 a 1).
  double get jugado {
    final total = _jugadas + cantidad;
    return total == 0 ? 1 : _jugadas / total;
  }

  /// No quedan preguntas nuevas: solo se puede repasar (sin premios hasta
  /// volver a tener internet).
  bool get enRepaso => cantidad == 0;

  /// Se puede repasar: el servidor lo permite y hay algo ya jugado.
  bool get hayRepaso => repaso && _vistas.isNotEmpty;

  /// Toca el modo repaso sin premios: sin nuevas, con repaso permitido y
  /// sin premios para lo repasado (se entra sin gastar Lámpara).
  bool get repasoSinPremios => enRepaso && hayRepaso && !repasoPremios;

  /// Sin nuevas y sin repaso: Trivia y ¡A girar! piden internet.
  bool get sinNada => enRepaso && !hayRepaso;

  /// Lee el lote guardado en el teléfono (si ya se descargó alguno).
  Future<void> cargar() => _carga ??= _leer();

  Future<File> _ruta() async {
    final dir = carpetaPrueba ?? await getApplicationSupportDirectory();
    return File('${dir.path}/$_archivo');
  }

  Future<void> _leer() async {
    try {
      final f = await _ruta();
      if (f.existsSync()) _desdeTexto(Cifra.descifrar(await f.readAsBytes()));
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'preguntas_guardadas.leer');
    }
  }

  static List<PreguntaGuardada> _lista(Object? l) => [
    if (l is List)
      for (final j in l)
        PreguntaGuardada.desdeJson(Map<String, dynamic>.from(j as Map)),
  ];

  /// Lo guardado: el lote, lo ya visto y los ajustes.
  void _desdeTexto(String texto) {
    final m = Map<String, dynamic>.from(jsonDecode(texto) as Map);
    _lote = _lista(m['lote']);
    _vistas = _lista(m['vistas']);
    _jugadas = (m['jugadas'] as num?)?.toInt() ?? 0;
    _renovado = DateTime.tryParse('${m['renovado']}');
    _ajustes(m['ajustes']);
  }

  void _ajustes(Object? a) {
    if (a is! Map) return;
    final pocas = a['aviso_pocas'];
    if (pocas is num) avisoPocas = pocas.toDouble().clamp(0.1, 1.0);
    final mundos = a['mundos_adelante'];
    if (mundos is num) mundosAdelante = mundos.toInt().clamp(0, 10);
    final r = a['repaso'];
    if (r is bool) repaso = r;
    final rp = a['repaso_premios'];
    if (rp is bool) repasoPremios = rp;
    final maximo = a['maximo'];
    if (maximo is num) tamano = maximo.toInt().clamp(10, 1000);
    final horas = a['renovar_horas'];
    if (horas is num) {
      renovarCada = Duration(hours: horas.toInt().clamp(1, 24 * 7));
    }
  }

  Future<void> _guardar() async {
    try {
      final f = await _ruta();
      await f.writeAsBytes(
        Cifra.cifrar(
          jsonEncode({
            'lote': [for (final p in _lote) p.aJson()],
            'vistas': [for (final p in _vistas) p.aJson()],
            'jugadas': _jugadas,
            'renovado': _renovado?.toIso8601String(),
            'ajustes': {
              'aviso_pocas': avisoPocas,
              'mundos_adelante': mundosAdelante,
              'repaso': repaso,
              'repaso_premios': repasoPremios,
              'maximo': tamano,
              'renovar_horas': renovarCada.inHours,
            },
          }),
        ),
        flush: true,
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'preguntas_guardadas.guardar');
    }
  }

  /// Usa este lote (lo que trajo el servidor) en lugar de todo lo guardado
  /// y lo guarda cifrado.
  Future<void> usarLote(List<PreguntaGuardada> lote) async {
    _lote = lote;
    _vistas = const [];
    _jugadas = 0;
    _avisosDeNuevo();
    _carga = Future.value();
    await _guardar();
  }

  void _avisosDeNuevo() {
    _avisoPocasDado = false;
    _avisoFinDado = false;
  }

  /// Suma las [nuevas] a las que quedan sin jugar (primero las nuevas, que
  /// ya vienen en el orden que pidió el servidor) y guarda. Sin repetir
  /// ninguna ni las ya jugadas.
  Future<void> reponer(List<PreguntaGuardada> nuevas) async {
    final conocidas = {
      for (final p in [..._lote, ..._vistas]) p.id,
    };
    _lote = [
      for (final p in nuevas)
        if (conocidas.add(p.id)) p,
      ..._lote,
    ].take(tamano).toList();
    _jugadas = 0;
    _avisosDeNuevo();
    _carga = Future.value();
    await _guardar();
  }

  /// Hace falta reponer: nunca se hizo, se jugó alguna, no queda ninguna o
  /// pasó el tiempo que dice el servidor (renovar_horas).
  bool get hayQueRenovar =>
      _renovado == null ||
      _jugadas > 0 ||
      cantidad == 0 ||
      DateTime.now().difference(_renovado!) > renovarCada;

  /// Saca las que regalan el libro en los mundos de [libros]: el servidor no
  /// debería mandarlas; si las manda, se descartan acá. Sin [libros] (la
  /// ruleta no tiene mundo) no se saca ninguna.
  static List<PreguntaGuardada> sinRegalos(
    List<PreguntaGuardada> preguntas,
    List<String>? libros,
  ) {
    if (libros == null) return preguntas;
    return [
      for (final p in preguntas)
        if (!(p.regalaElLibro && libros.contains(p.libro))) p,
    ];
  }

  /// Pide un lote al servidor (null si no contestó bien).
  Future<Map<dynamic, dynamic>?> _traer(
    SupabaseClient client,
    List<String>? libros, {
    required List<int> excluir,
    int? pedir,
  }) async {
    final r = await client
        .rpc<dynamic>(
          'trivia_lote',
          params: {'p_libros': libros, 'p_excluir': excluir, 'p_pedir': pedir},
        )
        .timeout(const Duration(seconds: 20));
    if (r is! Map || r['ok'] != true || r['preguntas'] is! List) return null;
    return r;
  }

  /// Repone por detrás (con internet) las preguntas ya jugadas con otras que
  /// nunca se jugaron: al azar de cada categoría (Trivia y ¡A girar!) y las
  /// de los [libros] de los mundos que siguen en la Aventura. Al servidor se
  /// le dice qué ya se tiene y qué ya se jugó, así no manda repetidas. Si
  /// manda alguna que regala el libro del mundo, se descarta y se pide el
  /// cambio (una sola vez). Si falla, queda lo que había y se juega igual.
  Future<void> renovar(
    SupabaseClient client, {
    List<String>? libros,
    bool forzar = false,
  }) async {
    if (!forzar && !hayQueRenovar) return;
    try {
      final conocidas = [
        for (final p in [..._lote, ..._vistas]) p.id,
      ];
      // Con un mundo nuevo se piden todas; si no, solo las que faltan.
      final r = await _traer(
        client,
        libros,
        excluir: conocidas,
        pedir: _lote.isEmpty || forzar
            ? null
            : math.max(tamano - _lote.length, 1),
      );
      if (r == null) return;
      _ajustes(r['ajustes']);
      _renovado = DateTime.now();
      final recibidas = _lista(r['preguntas']);
      final buenas = sinRegalos(recibidas, libros);
      if (buenas.length < recibidas.length) {
        Errores.anotar(
          StateError('El servidor mandó preguntas que regalan el libro'),
          StackTrace.current,
          'preguntas_guardadas.regalo',
        );
        final cambio = await _traer(
          client,
          libros,
          excluir: [...conocidas, for (final p in recibidas) p.id],
          pedir: recibidas.length - buenas.length,
        );
        if (cambio != null) {
          buenas.addAll(sinRegalos(_lista(cambio['preguntas']), libros));
        }
      }
      await reponer(buenas);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'preguntas_guardadas.renovar');
    }
  }

  PreguntaGuardada? porId(int id) {
    for (final p in _lote) {
      if (p.id == id) return p;
    }
    for (final p in _vistas) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// ¿[id] es una pregunta de repaso (ya jugada)?
  bool esRepaso(int id) =>
      _vistas.any((p) => p.id == id) && !_lote.any((p) => p.id == id);

  /// [n] preguntas para una ronda: primero las de esos [libros] y
  /// [formatos], después cualquiera. Sin nuevas, con [repaso] da de las ya
  /// jugadas. Vacío si no queda ninguna.
  List<PreguntaGuardada> ronda(
    int n, {
    List<String>? libros,
    List<String>? formatos,
    Set<int> sin = const {},
    bool repaso = false,
  }) {
    bool deFormato(PreguntaGuardada p) =>
        formatos == null || formatos.contains(p.formato);
    bool deLibro(PreguntaGuardada p) =>
        libros == null || libros.contains(p.libro);
    final libres = [
      for (final p
          in repaso
              ? (hayRepaso ? _vistas : const <PreguntaGuardada>[])
              : _lote)
        // En una parada (con libros) no se regala el libro de la cita.
        if (!sin.contains(p.id) && !(libros != null && p.regalaElLibro)) p,
    ]..shuffle(_azar);
    final elegidas = <PreguntaGuardada>[];
    for (final filtro in <bool Function(PreguntaGuardada)>[
      (p) => deLibro(p) && deFormato(p),
      deFormato,
      (_) => true,
    ]) {
      for (final p in libres) {
        if (elegidas.length >= n) break;
        if (filtro(p) && !elegidas.contains(p)) elegidas.add(p);
      }
    }
    return elegidas;
  }

  /// Una pregunta de esa categoría (para ¡A girar!); si no hay, cualquiera.
  /// Sin nuevas, con [repaso] una ya jugada.
  PreguntaGuardada? deCategoria(String categoria, {bool repaso = false}) {
    final todas = [
      ...repaso ? (hayRepaso ? _vistas : const <PreguntaGuardada>[]) : _lote,
    ]..shuffle(_azar);
    for (final p in todas) {
      if (p.categoria == categoria) return p;
    }
    return todas.isEmpty ? null : todas.first;
  }

  /// Ya se jugó: pasa a lo visto (para repasar; con internet se cambia por
  /// otra).
  Future<void> usar(int id) async {
    final p = _lote.where((x) => x.id == id).firstOrNull;
    if (p == null) return;
    _lote = [
      for (final x in _lote)
        if (x.id != id) x,
    ];
    _vistas = [..._vistas, p];
    if (_vistas.length > _maxVistas) {
      _vistas = _vistas.sublist(_vistas.length - _maxVistas);
    }
    _jugadas++;
    await _guardar();
  }

  /// El aviso que toca dar después de jugar una guardada (una sola vez cada
  /// uno): quedan pocas, o ya no quedan nuevas. Solo [sinConexion]: con
  /// internet se reponen por detrás y no hay nada que avisar. Null si
  /// ninguno.
  String? avisoParaDar({bool sinConexion = true}) {
    if (!sinConexion) return null;
    if (enRepaso && !_avisoFinDado) {
      _avisoFinDado = _avisoPocasDado = true;
      return textoSinPreguntasNuevas();
    }
    if (!enRepaso && jugado >= avisoPocas && !_avisoPocasDado) {
      _avisoPocasDado = true;
      return textoQuedanPocas();
    }
    return null;
  }
}

/// ¿La cita [referencia] («Génesis 3:1») es del libro [libro]?
bool _citaEsDelLibro(String? referencia, String libro) =>
    referencia != null &&
    (referencia == libro || referencia.startsWith('$libro '));

/// Para una pregunta de internet (todavía sin la respuesta): ¿alguna opción es
/// el libro de su propia cita? Entonces en un mundo de ese libro se acertaría
/// sin leer, y se descarta.
bool citaRegalaElLibro(String? referencia, List<String> opciones) =>
    opciones.any((o) => _citaEsDelLibro(referencia, o));

/// Al llegar al aviso (80 % de fábrica) sin conexión.
String textoQuedanPocas() => Interfaz.t(
  'trivia.sin_conexion.quedan_pocas',
  'Te quedan pocas preguntas guardadas. Conéctate a internet para recibir preguntas nuevas.',
);

/// Al jugar la última pregunta guardada sin conexión.
String textoSinPreguntasNuevas() => Interfaz.t(
  'trivia.sin_conexion.sin_preguntas',
  '¡Avanzaste muchísimo! Ya jugaste todas las preguntas guardadas en tu teléfono. Para preguntas nuevas necesitas internet. Mientras tanto puedes repasar, sin premios.',
);

/// Cartel al entrar a Trivia o ¡A girar! en modo repaso.
String textoModoRepaso() => Interfaz.t(
  'trivia.sin_conexion.modo_repaso',
  'Modo repaso: juegas con preguntas que ya viste. No dan premios hasta que vuelvas a tener internet y recibas preguntas nuevas.',
);
