import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

export 'ranking_datos.dart';

import '../../core/ui/numeros.dart';
import '../../games/comun/game_kit.dart';
import '../../core/interfaz/interfaz.dart';

/// Un juego que se puede desafiar. La lista viene del servidor
/// (app_config desafios.juegos): qué juegos, en qué orden, sus nombres, sus
/// reglas y cómo se muestra la marca. Los de preguntas (Trivia y ¡A girar!)
/// se juegan con las preguntas; los demás son minijuegos del catálogo
/// (CatalogoJuegos), los mismos de la lista de minijuegos.
@immutable
class JuegoDesafio {
  const JuegoDesafio._({
    required this.id,
    required this.nombreServidor,
    required this.cortoServidor,
    required this.reglasServidor,
    this.esMinijuego = true,
    this.ruleta = false,
    this.marca = 'tiempo',
    this.unidad = const ['', ''],
  });

  factory JuegoDesafio._desde(Map<String, dynamic> j) {
    List<String> par(Object? v) =>
        v is List && v.length >= 2 ? ['${v[0]}', '${v[1]}'] : const ['', ''];
    final id = '${j['id']}';
    final nombre = j['nombre'] is String ? j['nombre'] as String : id;
    return JuegoDesafio._(
      id: id,
      nombreServidor: nombre,
      cortoServidor: j['corto'] is String ? j['corto'] as String : nombre,
      reglasServidor: j['reglas'] is String ? j['reglas'] as String : '',
      esMinijuego: j['tipo'] != 'preguntas',
      ruleta: j['ruleta'] == true,
      marca: j['marca'] is String ? j['marca'] as String : 'tiempo',
      unidad: par(j['unidad']),
    );
  }

  final String id;
  final String nombreServidor;
  final String cortoServidor;
  final String reglasServidor;

  /// Minijuego (los dos juegan la misma partida) o de preguntas.
  final bool esMinijuego;

  /// De preguntas con categoría al azar (¡A girar!).
  final bool ruleta;

  /// Cómo se muestra la marca: «tiempo» (gana el más rápido), «puntos»
  /// (con [unidad]) o «tiempo_extra» (tiempo y [unidad]: filas).
  final String marca;

  /// Singular y plural de lo que se cuenta («oveja», «ovejas»).
  final List<String> unidad;

  /// Textos del servidor (desafios.juegos), como los nombres de los mundos.
  /// Los de preguntas de fábrica (sin lista del servidor), de la interfaz.
  String get nombre => switch (this) {
    _ when identical(this, trivia) => Interfaz.t(
      'desafio.desafio_repository.trivia',
      'Trivia',
    ),
    _ when identical(this, girar) => Interfaz.t(
      'desafio.desafio_repository.a_girar',
      '¡A girar!',
    ),
    _ => nombreServidor,
  };

  /// Nombre corto para las filas de la lista.
  String get corto => identical(this, trivia) || identical(this, girar)
      ? nombre
      : cortoServidor;

  /// Cómo se gana y cómo se desempata, para explicarlo antes de desafiar.
  String get reglas => identical(this, trivia) || identical(this, girar)
      ? Interfaz.t(
          'desafio.desafio_repository.juegas_tu_primero_hasta_tu_primer',
          'Juegas tú primero, hasta tu primer error. Después le toca a tu rival con las mismas preguntas. Gana el que acierta más; si empatan, el que respondió más rápido.',
        )
      : reglasServidor;

  /// «12 ovejas», «1 línea».
  String cuenta(int n) => '$n ${n == 1 ? unidad[0] : unidad[1]}'.trim();

  @override
  bool operator ==(Object other) => other is JuegoDesafio && other.id == id;

  @override
  int get hashCode => id.hashCode;

  /// Los de preguntas, que siempre están (se juegan sin el catálogo).
  static const trivia = JuegoDesafio._(
    id: 'trivia',
    nombreServidor: '',
    cortoServidor: '',
    reglasServidor: '',
    esMinijuego: false,
  );
  static const girar = JuegoDesafio._(
    id: 'girar',
    nombreServidor: '',
    cortoServidor: '',
    reglasServidor: '',
    esMinijuego: false,
    ruleta: true,
  );

  static List<JuegoDesafio> _lista = const [trivia, girar];

  /// Los juegos que se pueden desafiar, en el orden del servidor.
  static List<JuegoDesafio> get values => _lista;

  /// Toma la lista del servidor (app_config desafios.juegos). Sin lista,
  /// quedan los de preguntas.
  static void cargar(Map<String, dynamic> desafios) {
    final lista = desafios['juegos'];
    if (lista is! List) return;
    final juegos = [
      for (final j in lista)
        if (j is Map && j['id'] is String)
          JuegoDesafio._desde(Map<String, dynamic>.from(j)),
    ];
    if (juegos.isNotEmpty) _lista = juegos;
  }

  /// El juego con ese id (uno viejo que ya no está en la lista se arma con
  /// su id, para poder mostrar desafíos de antes).
  static JuegoDesafio desdeId(String? id) {
    for (final j in _lista) {
      if (j.id == id) return j;
    }
    if (id == null || id == trivia.id) return trivia;
    if (id == girar.id) return girar;
    return JuegoDesafio._(
      id: id,
      nombreServidor: id,
      cortoServidor: id,
      reglasServidor: '',
    );
  }
}

/// Marca de un jugador en un desafío de minijuego.
class MarcaVista {
  MarcaVista(Map<String, dynamic> j)
    : ms = (j['ms'] as num?)?.toInt() ?? 0,
      puntos = (j['puntos'] as num?)?.toInt() ?? 0,
      extra = (j['extra'] as num?)?.toInt() ?? 0,
      completo = j['completo'] != false;

  static MarcaVista? de(Object? j) =>
      j is Map ? MarcaVista(Map<String, dynamic>.from(j)) : null;

  final int ms;
  final int puntos;
  final int extra;
  final bool completo;

  /// «35,2 s», «1:05,3 · 12 líneas», «340 puntos» o «sin terminar».
  String texto(JuegoDesafio juego) {
    if (juego.marca == 'puntos') return juego.cuenta(puntos);
    if (juego.marca != 'tiempo_extra' && !completo) {
      return Interfaz.t(
        'desafio.desafio_repository.sin_terminar',
        'sin terminar',
      );
    }
    final tiempo = tiempoTexto(ms);
    return juego.marca == 'tiempo_extra'
        ? '$tiempo · ${juego.cuenta(extra)}'
        : tiempo;
  }

  /// Solo el número principal, para las filas de la lista: «165», «12»,
  /// «35,2 s» o «1:05,3».
  String corto(JuegoDesafio juego) => switch (juego.marca) {
    'puntos' => numeroCorto(puntos),
    'tiempo_extra' => tiempoTexto(ms),
    _ => completo ? tiempoTexto(ms) : '—',
  };

  /// «35,2 s» o «1:05,3».
  static String tiempoTexto(int ms) {
    final decimas = (ms / 100).round();
    final min = decimas ~/ 600;
    final seg = (decimas % 600) / 10;
    final s = seg.toStringAsFixed(1).replaceAll('.', ',');
    return min > 0 ? '$min:${s.padLeft(4, '0')}' : '$s s';
  }
}

/// Un desafío visto por mí (lo arma `desafio_ver` en el servidor).
class Desafio {
  Desafio(Map<String, dynamic> j)
    : id = (j['id'] as num).toInt(),
      juego = JuegoDesafio.desdeId(j['juego'] as String?),
      soyRetador = j['soy_retador'] == true,
      otro = j['otro'] as String?,
      otroNombre =
          (j['otro_nombre'] as String?) ??
          Interfaz.t('desafio.desafio_repository.jugador', 'Jugador'),
      otroPersonaje = (j['otro_personaje'] as String?) ?? 'ovejita',
      otroColor = j['otro_color'] as String?,
      estado = (j['estado'] as String?) ?? 'esperando',
      misAciertos = (j['mis_aciertos'] as num?)?.toInt() ?? 0,
      susAciertos = (j['sus_aciertos'] as num?)?.toInt(),
      resultado = j['resultado'] as String?,
      abandono = j['abandono'] as String?,
      premio = j['premio'] is Map
          ? Map<String, dynamic>.from(j['premio'] as Map)
          : null,
      cobrado = j['cobrado'] == true,
      perlas = (j['perlas'] as num?)?.toInt() ?? 0,
      marcadorFinal = Marcador.de(j['marcador']),
      miMarca = MarcaVista.de(j['mi_marca']),
      suMarca = MarcaVista.de(j['su_marca']),
      vence = DateTime.tryParse('${j['vence']}')?.toLocal(),
      revanchaDe = (j['revancha_de'] as num?)?.toInt(),
      revanchaId = (j['revancha_id'] as num?)?.toInt(),
      revanchaHasta = DateTime.tryParse('${j['revancha_hasta']}')?.toLocal(),
      misTarjetas = j['mis_tarjetas'] is List
          ? _textos(j['mis_tarjetas'])
          : null,
      susTarjetas = j['sus_tarjetas'] is List
          ? _textos(j['sus_tarjetas'])
          : null;

  /// ¡A girar!: las tarjetas (categorías ganadas) de cada uno; null en los
  /// demás juegos.
  final Set<String>? misTarjetas;
  final Set<String>? susTarjetas;

  final int id;
  final JuegoDesafio juego;
  final bool soyRetador;
  final String? otro;
  final String otroNombre;
  final String otroPersonaje;
  final String? otroColor;

  /// retador, esperando, rival, terminado, rechazado, vencido, anulado.
  final String estado;
  final int misAciertos;

  /// Los del otro: solo cuando terminó.
  final int? susAciertos;

  /// gane, perdi o empate (al terminar).
  final String? resultado;

  /// yo u otro, si alguien abandonó.
  final String? abandono;
  final Map<String, dynamic>? premio;
  final bool cobrado;

  /// Mis perlas ganadas en total.
  final int perlas;

  /// Al terminar: todos los datos de los dos y lo que decidió.
  final Marcador? marcadorFinal;

  /// Minijuegos: mi marca y la del otro (la suya, al terminar).
  final MarcaVista? miMarca;
  final MarcaVista? suMarca;
  final DateTime? vence;

  /// Si es una revancha: el desafío original.
  final int? revanchaDe;

  /// Si tuvo revancha: el desafío de la revancha.
  final int? revanchaId;

  /// Hasta cuándo puedo pedir la revancha (null: no puedo, porque desafié
  /// yo, ya se usó o venció). Lo decide el servidor.
  final DateTime? revanchaHasta;

  bool get terminado => estado == 'terminado';

  /// «acertaste 7» (preguntas) o «tu marca: 35,2 s» (minijuegos).
  String get miResumen => juego.esMinijuego
      ? Interfaz.f('desafio.desafio_repository.tu_marca', 'tu marca: {1}', [
          miMarca?.texto(juego) ??
              Interfaz.t(
                'desafio.desafio_repository.sin_terminar_2',
                'sin terminar',
              ),
        ])
      : Interfaz.f('desafio.desafio_repository.acertaste', 'acertaste {1}', [
          misAciertos,
        ]);

  /// Corto, para una sola línea: «165 a 165» o «35,2 s a 41,0 s».
  String get marcadorCorto => juego.esMinijuego
      ? '${miMarca?.corto(juego) ?? '—'} a ${suMarca?.corto(juego) ?? '—'}'
      : '${numeroCorto(misAciertos)} a ${numeroCorto(susAciertos ?? 0)}';

  /// Me toca jugar a mí.
  bool get meToca =>
      (soyRetador && estado == 'retador') ||
      (!soyRetador && (estado == 'esperando' || estado == 'rival'));

  /// Lo puedo rechazar (todavía no empecé mi turno).
  bool get puedoRechazar => !soyRetador && estado == 'esperando';

  int premioDe(String clave) => (premio?[clave] as num?)?.toInt() ?? 0;
}

/// Una fila del marcador final: un dato de los dos jugadores.
class FilaMarcador {
  FilaMarcador(Map<String, dynamic> j)
    : id = (j['id'] as String?) ?? '',
      orden = (j['orden'] as String?) ?? 'info',
      yo = (j['yo'] as num?)?.toInt() ?? 0,
      otro = (j['otro'] as num?)?.toInt() ?? 0,
      mejor = j['mejor'] as String?;

  /// aciertos, tiempo, piedras, ovejas…
  final String id;

  /// mas, menos o info (solo se muestra).
  final String orden;
  final int yo;
  final int otro;

  /// yo u otro (quién fue mejor en este dato), o null si empataron.
  final String? mejor;

  /// Es un tiempo en milisegundos.
  bool get esTiempo =>
      id == 'tiempo' || id == 'aguanto' || id == 'ultima' || id == 'promedio';
}

/// Marcador final de un desafío (lo arma el servidor).
class Marcador {
  Marcador(Map<String, dynamic> j)
    : filas = [
        for (final f in (j['filas'] as List? ?? const []))
          FilaMarcador(Map<String, dynamic>.from(f as Map)),
      ],
      decidio = j['decidio'] as String?;

  static Marcador? de(Object? j) =>
      j is Map ? Marcador(Map<String, dynamic>.from(j)) : null;

  final List<FilaMarcador> filas;

  /// El dato que decidió (null: empataron en todo). «valida»: una de las
  /// marcas no terminó o no vale.
  final String? decidio;
}

/// Pregunta de mi turno (sin la respuesta correcta).
class PreguntaDesafio {
  PreguntaDesafio(Map<String, dynamic> j)
    : idx = (j['idx'] as num).toInt(),
      numero = (j['numero'] as num).toInt(),
      maximo = (j['maximo'] as num).toInt(),
      aciertos = (j['aciertos'] as num?)?.toInt() ?? 0,
      pregunta = j['pregunta'] as String,
      opciones = [for (final o in j['opciones'] as List) '$o'],
      categoria = j['categoria'] as String?,
      segundos = (j['segundos'] as num?)?.toInt() ?? 10,
      restante = (j['restante'] as num?)?.toDouble() ?? 10,
      ruleta = j['ruleta'] == true,
      tarjetas = _textos(j['tarjetas']),
      tarjetasRival = _textos(j['tarjetas_rival']);

  /// ¡A girar!: la pregunta salió de girar la ruleta (cae en [categoria]).
  final bool ruleta;

  /// Las categorías que ya ganó cada uno (tarjetas).
  final Set<String> tarjetas;
  final Set<String> tarjetasRival;

  final int idx;
  final int numero;
  final int maximo;
  final int aciertos;
  final String pregunta;
  final List<String> opciones;
  final String? categoria;
  final int segundos;

  /// Segundos que le quedan (si se volvió a pedir, el reloj no se reinicia).
  final double restante;
}

/// Respuesta del servidor a una pregunta.
class RespuestaDesafio {
  RespuestaDesafio(this.json)
    : correcta = json['correcta'] == true,
      aTiempo = json['a_tiempo'] != false,
      correctIndex = (json['correct_index'] as num?)?.toInt() ?? 0,
      aciertos = (json['aciertos'] as num?)?.toInt() ?? 0,
      fin = json['fin'] == true,
      explicacion = json['explicacion'] as String?,
      referencia = json['referencia'] as String?,
      tarjetas = _textos(json['tarjetas']);

  final Map<String, dynamic> json;

  /// ¡A girar!: mis tarjetas después de responder.
  final Set<String> tarjetas;
  final bool correcta;
  final bool aTiempo;
  final int correctIndex;
  final int aciertos;
  final bool fin;
  final String? explicacion;
  final String? referencia;

  /// Al terminar el turno, el desafío actualizado.
  Desafio? get desafio => fin && json['id'] != null ? Desafio(json) : null;
}

/// Amigo para desafiar en un juego.
class AmigoDesafio {
  AmigoDesafio(Map<String, dynamic> j)
    : pid = j['pid'] as String,
      nombre =
          (j['name'] as String?) ??
          Interfaz.t('desafio.desafio_repository.jugador_2', 'Jugador'),
      personaje = (j['character_id'] as String?) ?? 'ovejita',
      color = j['avatar_color'] as String?,
      perlas = (j['perlas'] as num?)?.toInt() ?? 0,
      estado = (j['estado'] as String?) ?? 'libre',
      libreDesde = DateTime.tryParse('${j['libre_desde']}')?.toLocal(),
      revanchaJuego = j['revancha_juego'] as String?;

  final String pid;
  final String nombre;
  final String personaje;
  final String? color;
  final int perlas;

  /// libre, pendiente, jugaron, rechazo o no_juega.
  final String estado;
  final DateTime? libreDesde;

  /// Si me desafió hace poco y ya jugamos: el juego de la revancha que puedo
  /// pedirle (una vez, hasta [libreDesde]).
  final String? revanchaJuego;

  /// Puedo pedirle la revancha en [juego].
  bool puedeRevancha(JuegoDesafio juego) =>
      estado == 'jugaron' && revanchaJuego == juego.id;
}

/// Desafío con un amigo o compañero de rebaño que todavía no está libre:
/// hay uno abierto (pendiente) o jugaron/rechazó hace poco.
class EstadoDesafio {
  const EstadoDesafio(this.estado, this.libre, {this.revanchaJuego});

  /// pendiente, jugaron o rechazo.
  final String estado;

  /// Cuándo se puede desafiar de nuevo (null si hay uno abierto).
  final DateTime? libre;

  /// Juego de la revancha que puedo pedir (hasta [libre]); null si no hay.
  final String? revanchaJuego;

  /// La revancha que puedo pedir ahora, o null.
  JuegoDesafio? get revancha => estado == 'jugaron' && revanchaJuego != null
      ? JuegoDesafio.desdeId(revanchaJuego)
      : null;

  /// Texto del botón apagado: «Desafiado» o «En 5 h».
  String get etiqueta {
    final l = libre;
    if (estado == 'pendiente' || l == null) {
      return Interfaz.t('desafio.desafio_repository.desafiado', 'Desafiado');
    }
    final m = l.difference(DateTime.now()).inMinutes;
    return m < 60
        ? Interfaz.f('desafio.desafio_repository.en_min', 'En {1} min', [
            m.clamp(1, 59),
          ])
        : Interfaz.f('desafio.desafio_repository.en_h', 'En {1} h', [
            (m / 60).ceil(),
          ]);
  }
}

/// Habla con las funciones `desafio_*` del servidor.
class DesafioRepository {
  DesafioRepository(this._client);

  final SupabaseClient _client;

  /// Sube cada vez que un desafío cambia (se crea, se juega, se abandona o
  /// se rechaza): las pantallas con botones «Desafiar» lo escuchan y se
  /// actualizan solas, sin tener que salir y volver a entrar.
  static final cambios = ValueNotifier<int>(0);

  static const _cambian = {
    'desafio_crear',
    'desafio_azar',
    'desafio_responder',
    'desafio_mini_terminar',
    'desafio_abandonar',
    'desafio_rechazar',
    'desafio_cobrar',
  };

  Future<Map<String, dynamic>> _rpc(
    String fn, [
    Map<String, dynamic>? params,
  ]) async {
    final r = await _client.rpc<dynamic>(fn, params: params);
    if (_cambian.contains(fn)) cambios.value++;
    return r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
  }

  Future<List<AmigoDesafio>> amigos(JuegoDesafio juego) async {
    final rows = await _client.rpc<List<dynamic>>(
      'desafio_amigos',
      params: {'p_juego': juego.id},
    );
    return [
      for (final r in rows) AmigoDesafio(Map<String, dynamic>.from(r as Map)),
    ];
  }

  /// Un jugador cualquiera de mi edad para desafiar en [juego] (amigo o no),
  /// con el estado de la pareja. Null si no se lo puede desafiar.
  Future<AmigoDesafio?> jugador(JuegoDesafio juego, String pid) async {
    final rows = await _client.rpc<List<dynamic>>(
      'desafio_jugador',
      params: {'p_juego': juego.id, 'p_pid': pid},
    );
    if (rows.isEmpty) return null;
    return AmigoDesafio(Map<String, dynamic>.from(rows.first as Map));
  }

  /// Con quién no se puede desafiar ahora (por id del jugador).
  Future<Map<String, EstadoDesafio>> estados() async {
    final rows = await _client.rpc<List<dynamic>>('desafio_estados');
    return {
      for (final r in rows)
        '${(r as Map)['pid']}': EstadoDesafio(
          (r['estado'] as String?) ?? 'pendiente',
          DateTime.tryParse('${r['libre_desde']}')?.toLocal(),
          revanchaJuego: r['revancha_juego'] as String?,
        ),
    };
  }

  /// Crea el desafío. Devuelve {ok, id} o {ok: false, reason}.
  Future<Map<String, dynamic>> crear(String rival, JuegoDesafio juego) =>
      _rpc('desafio_crear', {'p_rival': rival, 'p_juego': juego.id});

  /// Desafío contra un rival al azar de mi grupo y de liga parecida.
  /// Devuelve {ok, id, rival, rival_nombre} o {ok: false, reason}.
  Future<Map<String, dynamic>> azar(JuegoDesafio juego) =>
      _rpc('desafio_azar', {'p_juego': juego.id});

  /// Respuesta cruda de `ranking_liga` (para guardar copia sin conexión).
  Future<Object?> rankingCrudo({required bool amigos}) =>
      _client.rpc<Object?>('ranking_liga', params: {'p_amigos': amigos});

  /// Empieza mi turno de minijuego: {ok, semilla, nivel_edad, datos} o
  /// {ok: false, reason} (con el desafío si cuenta como abandono).
  Future<Map<String, dynamic>> miniEmpezar(int id) =>
      _rpc('desafio_mini_empezar', {'p_id': id});

  /// Manda mi marca; devuelve el desafío actualizado (o null).
  Future<Desafio?> miniTerminar(int id, MarcaDesafio m) async {
    final r = await _rpc('desafio_mini_terminar', {
      'p_id': id,
      'p_ms': m.ms,
      'p_puntos': m.puntos,
      'p_extra': m.extra,
      'p_completo': m.completo,
      'p_datos': m.datos,
    });
    return r['ok'] == true && r['id'] != null ? Desafio(r) : null;
  }

  /// Pregunta actual de mi turno, o null si ya no me toca.
  Future<PreguntaDesafio?> pregunta(int id) async {
    final r = await _rpc('desafio_pregunta', {'p_id': id});
    return r['ok'] == true ? PreguntaDesafio(r) : null;
  }

  Future<RespuestaDesafio?> responder(int id, int idx, int opcion) async {
    final r = await _rpc('desafio_responder', {
      'p_id': id,
      'p_idx': idx,
      'p_opcion': opcion,
    });
    return r['ok'] == true ? RespuestaDesafio(r) : null;
  }

  Future<Desafio?> abandonar(int id) async {
    final r = await _rpc('desafio_abandonar', {'p_id': id});
    return r['ok'] == true && r['id'] != null ? Desafio(r) : null;
  }

  Future<bool> rechazar(int id) async =>
      (await _rpc('desafio_rechazar', {'p_id': id}))['ok'] == true;

  /// Cobra mi premio. Devuelve la respuesta (con los totales) o null.
  Future<Map<String, dynamic>?> cobrar(int id) async {
    final r = await _rpc('desafio_cobrar', {'p_id': id});
    return r['ok'] == true ? r : null;
  }

  Future<Desafio?> ver(int id) async {
    final r = await _rpc('desafio_ver', {'p_id': id});
    return r['id'] != null ? Desafio(r) : null;
  }

  /// Respuesta cruda de `desafio_lista` (para guardar copia sin conexión).
  Future<Object?> listaCruda() => _client.rpc<Object?>('desafio_lista');

  static List<Desafio> desdeLista(Object? data) => [
    for (final r in (data as List? ?? const []))
      Desafio(Map<String, dynamic>.from(r as Map)),
  ];
}

/// Una lista de textos del servidor (vacía si no vino).
Set<String> _textos(Object? v) => {
  for (final x in v is List ? v : const []) '$x',
};
