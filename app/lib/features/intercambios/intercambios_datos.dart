import 'package:supabase_flutter/supabase_flutter.dart';

/// Un jugador en un intercambio.
class Jugador {
  const Jugador({
    required this.id,
    required this.nombre,
    required this.personaje,
    this.color,
  });

  final String id;
  final String nombre;
  final String personaje;
  final String? color;

  factory Jugador.desdeJson(Map<String, dynamic> j) => Jugador(
    id: '${j['user_id']}',
    nombre: '${j['nombre'] ?? 'Jugador'}',
    personaje: '${j['personaje'] ?? 'ovejita'}',
    color: j['color'] as String?,
  );
}

/// Un objeto en un intercambio (con su imagen suelta).
class ObjetoIntercambio {
  const ObjetoIntercambio({
    required this.id,
    required this.nombre,
    required this.imagen,
    this.loTiene = false,
  });

  final String id;
  final String nombre;
  final String imagen;

  /// El otro jugador ya lo tiene (se puede ofrecer igual).
  final bool loTiene;

  factory ObjetoIntercambio.desdeJson(Map<String, dynamic> j) =>
      ObjetoIntercambio(
        id: '${j['id']}',
        nombre: '${j['nombre'] ?? ''}',
        imagen: '${j['imagen'] ?? ''}',
        loTiene: j['lo_tiene'] == true,
      );
}

/// Un intercambio tal como lo devuelve intercambio_lista.
class Intercambio {
  const Intercambio({
    required this.id,
    required this.estado,
    required this.regalo,
    required this.soyQuienOfrece,
    required this.de,
    required this.para,
    required this.ofrece,
    this.pide,
  });

  final int id;

  /// ofrecido, contraoferta, hecho, rechazado, cancelado, vencido, fallido.
  final String estado;
  final bool regalo;
  final bool soyQuienOfrece;
  final Jugador de;
  final Jugador para;
  final ObjetoIntercambio ofrece;
  final ObjetoIntercambio? pide;

  bool get abierto => estado == 'ofrecido' || estado == 'contraoferta';

  /// Me toca responder a mí.
  bool get meToca =>
      (estado == 'ofrecido' && !soyQuienOfrece) ||
      (estado == 'contraoferta' && soyQuienOfrece);

  Jugador get otro => soyQuienOfrece ? para : de;

  factory Intercambio.desdeJson(Map<String, dynamic> j) => Intercambio(
    id: (j['id'] as num).toInt(),
    estado: '${j['estado']}',
    regalo: j['regalo'] == true,
    soyQuienOfrece: j['soy'] == 'de',
    de: Jugador.desdeJson(Map<String, dynamic>.from(j['de'] as Map)),
    para: Jugador.desdeJson(Map<String, dynamic>.from(j['para'] as Map)),
    ofrece: ObjetoIntercambio.desdeJson(
      Map<String, dynamic>.from(j['ofrece'] as Map),
    ),
    pide: j['pide'] is Map
        ? ObjetoIntercambio.desdeJson(
            Map<String, dynamic>.from(j['pide'] as Map),
          )
        : null,
  );
}

/// Llamadas al servidor (él valida todo: amigos, edad, repetidos, topes).
class IntercambiosDatos {
  const IntercambiosDatos(this._c);

  final SupabaseClient _c;

  Future<Map<String, dynamic>> _rpc(String f, [Map<String, dynamic>? p]) async {
    final r = await _c.rpc<dynamic>(f, params: p);
    return r is Map ? Map<String, dynamic>.from(r) : const {};
  }

  Future<List<Map<String, dynamic>>> _lista(
    String f, [
    Map<String, dynamic>? p,
  ]) async {
    final r = await _c.rpc<dynamic>(f, params: p);
    return [
      for (final x in (r as List? ?? const []))
        Map<String, dynamic>.from(x as Map),
    ];
  }

  Future<List<({Jugador jugador, bool loTiene})>> amigos(String objeto) async =>
      [
        for (final j in await _lista('intercambio_amigos', {'p_obj': objeto}))
          (jugador: Jugador.desdeJson(j), loTiene: j['lo_tiene'] == true),
      ];

  Future<Map<String, dynamic>> ofrecer(
    String amigo,
    String objeto, {
    bool regalo = false,
  }) => _rpc('intercambio_ofrecer', {
    'p_para': amigo,
    'p_obj': objeto,
    'p_regalo': regalo,
  });

  Future<List<ObjetoIntercambio>> opciones(int id) async => [
    for (final j in await _lista('intercambio_opciones', {'p_id': id}))
      ObjetoIntercambio.desdeJson(j),
  ];

  Future<Map<String, dynamic>> responder(
    int id,
    String accion, {
    String? objeto,
  }) => _rpc('intercambio_responder', {
    'p_id': id,
    'p_accion': accion,
    'p_obj': objeto,
  });

  Future<Map<String, dynamic>> decidir(int id, {required bool aceptar}) =>
      _rpc('intercambio_decidir', {'p_id': id, 'p_aceptar': aceptar});

  Future<List<Intercambio>> lista() async => [
    for (final j in await _lista('intercambio_lista')) Intercambio.desdeJson(j),
  ];
}
