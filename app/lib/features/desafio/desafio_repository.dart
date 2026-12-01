import 'package:supabase_flutter/supabase_flutter.dart';

/// Juegos que se pueden desafiar.
enum JuegoDesafio {
  trivia('trivia', 'Trivia'),
  girar('girar', '¡A girar!');

  const JuegoDesafio(this.id, this.nombre);

  final String id;
  final String nombre;

  static JuegoDesafio desdeId(String? id) =>
      id == 'girar' ? JuegoDesafio.girar : JuegoDesafio.trivia;
}

/// Un desafío visto por mí (lo arma `desafio_ver` en el servidor).
class Desafio {
  Desafio(Map<String, dynamic> j)
    : id = (j['id'] as num).toInt(),
      juego = JuegoDesafio.desdeId(j['juego'] as String?),
      soyRetador = j['soy_retador'] == true,
      otro = j['otro'] as String?,
      otroNombre = (j['otro_nombre'] as String?) ?? 'Jugador',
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
      vence = DateTime.tryParse('${j['vence']}')?.toLocal();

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
  final DateTime? vence;

  bool get terminado => estado == 'terminado';

  /// Me toca jugar a mí.
  bool get meToca =>
      (soyRetador && estado == 'retador') ||
      (!soyRetador && (estado == 'esperando' || estado == 'rival'));

  /// Lo puedo rechazar (todavía no empecé mi turno).
  bool get puedoRechazar => !soyRetador && estado == 'esperando';

  int premioDe(String clave) => (premio?[clave] as num?)?.toInt() ?? 0;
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
      restante = (j['restante'] as num?)?.toDouble() ?? 10;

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
      referencia = json['referencia'] as String?;

  final Map<String, dynamic> json;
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
      nombre = (j['name'] as String?) ?? 'Jugador',
      personaje = (j['character_id'] as String?) ?? 'ovejita',
      color = j['avatar_color'] as String?,
      perlas = (j['perlas'] as num?)?.toInt() ?? 0,
      estado = (j['estado'] as String?) ?? 'libre',
      libreDesde = DateTime.tryParse('${j['libre_desde']}')?.toLocal();

  final String pid;
  final String nombre;
  final String personaje;
  final String? color;
  final int perlas;

  /// libre, pendiente, jugaron, rechazo o no_juega.
  final String estado;
  final DateTime? libreDesde;
}

/// Habla con las funciones `desafio_*` del servidor.
class DesafioRepository {
  DesafioRepository(this._client);

  final SupabaseClient _client;

  Future<Map<String, dynamic>> _rpc(
    String fn, [
    Map<String, dynamic>? params,
  ]) async {
    final r = await _client.rpc<dynamic>(fn, params: params);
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

/// Un puesto del ranking de la liga.
class FilaRanking {
  FilaRanking(Map<String, dynamic> j)
    : puesto = (j['puesto'] as num?)?.toInt() ?? 0,
      pid = j['pid'] as String?,
      nombre = (j['nombre'] as String?) ?? 'Jugador',
      personaje = (j['personaje'] as String?) ?? 'ovejita',
      color = j['color'] as String?,
      perlas = (j['perlas'] as num?)?.toInt() ?? 0,
      esYo = j['es_yo'] == true;

  final int puesto;
  final String? pid;
  final String nombre;
  final String personaje;
  final String? color;
  final int perlas;
  final bool esYo;
}

/// Ranking de mi liga o de mis amigos, con mi puesto (null si todavía no
/// gané ninguna perla).
class Ranking {
  Ranking(Object? data)
    : lista = [
        for (final r
            in ((data is Map ? data['lista'] : null) as List? ?? const []))
          FilaRanking(Map<String, dynamic>.from(r as Map)),
      ],
      miPuesto = data is Map && data['yo'] is Map
          ? ((data['yo'] as Map)['puesto'] as num?)?.toInt()
          : null;

  final List<FilaRanking> lista;
  final int? miPuesto;
}
