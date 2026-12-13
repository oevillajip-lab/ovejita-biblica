import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/interfaz/interfaz.dart';

/// Un compañero en el reto de lectura.
class ParticipanteReto {
  ParticipanteReto(Map<String, dynamic> j)
    : pid = '${j['pid']}',
      nombre =
          (j['nombre'] as String?) ??
          Interfaz.t('reto.reto_datos.jugador', 'Jugador'),
      leidos = (j['leidos'] as num?)?.toInt() ?? 0,
      aciertos = (j['aciertos'] as num?)?.toInt() ?? 0,
      esYo = j['es_yo'] == true,
      toqueHoy = j['toque_hoy'] == true;

  final String pid;
  final String nombre;
  final int leidos;
  final int aciertos;
  final bool esYo;

  /// Ya le mandé ánimo hoy.
  final bool toqueHoy;
}

/// El reto de lectura del rebaño (servidor: reto_ver).
class Reto {
  Reto(Map<String, dynamic> j)
    : id = (j['id'] as num).toInt(),
      capitulos = [for (final c in (j['capitulos'] as List? ?? const [])) '$c'],
      hasta = DateTime.parse('${j['hasta']}').toLocal(),
      examenHasta = DateTime.parse('${j['examen_hasta']}').toLocal(),
      estado = (j['estado'] as String?) ?? 'lectura',
      ganador = j['ganador'] as String?,
      preguntas = (j['preguntas'] as num?)?.toInt() ?? 0,
      unido = j['unido'] == true,
      misLeidos = {
        for (final c in (j['mis_leidos'] as List? ?? const [])) '$c',
      },
      examenHecho = j['examen_hecho'] == true,
      participantes = [
        for (final p in (j['participantes'] as List? ?? const []))
          ParticipanteReto(Map<String, dynamic>.from(p as Map)),
      ];

  final int id;
  final List<String> capitulos;
  final DateTime hasta;
  final DateTime examenHasta;

  /// lectura, examen o cerrado.
  final String estado;
  final String? ganador;
  final int preguntas;
  final bool unido;
  final Set<String> misLeidos;
  final bool examenHecho;
  final List<ParticipanteReto> participantes;
}

/// Lo que muestra la sección del reto.
class DatosReto {
  DatosReto(Map<String, dynamic> j)
    : soyPastor = j['soy_pastor'] == true,
      puedeCrear = j['puede_crear'] == true,
      proximoDesde = DateTime.tryParse('${j['proximo_desde']}')?.toLocal(),
      diasMin = (j['dias_min'] as num?)?.toInt() ?? 3,
      diasMax = (j['dias_max'] as num?)?.toInt() ?? 7,
      toques = [for (final t in (j['toques'] as List? ?? const [])) '$t'],
      reto = j['reto'] is Map
          ? Reto(Map<String, dynamic>.from(j['reto'] as Map))
          : null;

  final bool soyPastor;
  final bool puedeCrear;
  final DateTime? proximoDesde;
  final int diasMin;
  final int diasMax;
  final List<String> toques;
  final Reto? reto;
}

/// El reto del día (servidor: reto_dia).
class RetoDia {
  RetoDia(Map<String, dynamic> j)
    : ref = '${j['ref']}',
      segundos = (j['segundos'] as num?)?.toInt() ?? 30,
      semillas = (j['semillas'] as num?)?.toInt() ?? 100,
      enRebano = j['en_rebano'] == true,
      hecho = j['hecho'] == true;

  final String ref;
  final int segundos;
  final int semillas;
  final bool enRebano;

  /// Ya se leyó hoy (la app lo marca al terminar, sin esperar al servidor).
  bool hecho;
}

/// Semillas del rebaño y de cada miembro (servidor: rebano_semillas).
class SemillasRebano {
  SemillasRebano(Map<String, dynamic> j)
    : mes = (j['mes'] as num?)?.toInt() ?? 0,
      total = (j['total'] as num?)?.toInt() ?? 0,
      titulo = Map<String, dynamic>.from(j['titulo'] as Map? ?? const {}),
      miembros = [
        for (final m in (j['miembros'] as List? ?? const []))
          Map<String, dynamic>.from(m as Map),
      ];

  final int mes;
  final int total;
  final Map<String, dynamic> titulo;
  final List<Map<String, dynamic>> miembros;

  String get tituloNombre =>
      (titulo['nombre'] as String?) ??
      Interfaz.t('reto.reto_datos.sembradores', 'Sembradores');
  String get tituloColor => (titulo['color'] as String?) ?? 'gris';
  String? get tituloIcono => titulo['icono'] as String?;
}

/// Habla con las funciones del reto en el servidor.
class RetoRepositorio {
  RetoRepositorio(this._client);

  final SupabaseClient _client;

  Future<Map<String, dynamic>> _rpc(
    String fn, [
    Map<String, dynamic>? params,
  ]) async {
    final r = await _client.rpc<dynamic>(fn, params: params);
    return r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
  }

  Future<DatosReto> ver() async => DatosReto(await _rpc('reto_ver'));
  Future<RetoDia> dia() async => RetoDia(await _rpc('reto_dia'));
  Future<SemillasRebano> semillas() async =>
      SemillasRebano(await _rpc('rebano_semillas'));

  /// Qué leyó el rebaño de un libro (para el pastor).
  Future<Map<String, dynamic>> lectura(String libro) =>
      _rpc('rebano_lectura', {'p_libro': libro});

  /// Pasaje de ~30 s que menos leyó el rebaño y que no se propuso.
  Future<Map<String, dynamic>> pasajeSugerido() =>
      _rpc('rebano_pasaje_sugerido');

  Future<Map<String, dynamic>> crear(List<String> capitulos, int dias) =>
      _rpc('reto_crear', {'p_capitulos': capitulos, 'p_dias': dias});
  Future<Map<String, dynamic>> editar(int id, int dias) =>
      _rpc('reto_editar', {'p_id': id, 'p_dias': dias});
  Future<Map<String, dynamic>> cancelar(int id) =>
      _rpc('reto_cancelar', {'p_id': id});
  Future<Map<String, dynamic>> unirse(int id) =>
      _rpc('reto_unirse', {'p_id': id});
  Future<Map<String, dynamic>> toque(String pid, int mensaje) =>
      _rpc('reto_toque', {'p_user': pid, 'p_mensaje': mensaje});
  Future<Map<String, dynamic>> pregunta(int id) =>
      _rpc('reto_examen_pregunta', {'p_id': id});
  Future<Map<String, dynamic>> responder(int id, int idx, int opcion) => _rpc(
    'reto_examen_responder',
    {'p_id': id, 'p_idx': idx, 'p_opcion': opcion},
  );
  Future<Map<String, dynamic>> liga({required bool general}) =>
      _rpc('liga_sabiduria', {'p_general': general});
}

/// «en 2 d», «en 5 h» o «en 30 min».
String faltaPara(DateTime hora) {
  final m = hora.difference(DateTime.now()).inMinutes;
  if (m <= 0) return 'ya';
  if (m < 60) return Interfaz.f('reto.reto_datos.en_min', 'en {1} min', [m]);
  if (m < 48 * 60) {
    return Interfaz.f('reto.reto_datos.en_h', 'en {1} h', [(m / 60).ceil()]);
  }
  return Interfaz.f('reto.reto_datos.en_d', 'en {1} d', [(m / 1440).ceil()]);
}
