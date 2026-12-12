// Estado general: lecturas en curso y premios recibidos.
part of '../app_state.dart';

/// Lo que llegó al reconectarse: premios de las partidas jugadas sin
/// conexión.
/// Qué dejó leer un capítulo: nada, una Lámpara, o una Lámpara que llega
/// al reconectarse (se leyó sin conexión).
enum PremioLectura { ninguno, lampara, pendiente }

/// Una lectura (capítulo) o historia empezada para ganar una Lámpara. Sin
/// conexión no hay [id]: se mide el tiempo en el teléfono y el premio llega
/// al reconectarse.
class LecturaEnCurso {
  const LecturaEnCurso({
    required this.tipo,
    required this.ref,
    required this.id,
    required this.segundos,
    required this.empezo,
  });

  /// 'capitulo' ('GEN:12') o 'historia' ('eden|La creación').
  final String tipo;
  final String ref;
  final int? id;
  final int segundos;
  final DateTime empezo;
}

class PremiosRecibidos {
  const PremiosRecibidos({
    required this.partidas,
    required this.steps,
    required this.espigas,
    required this.talentos,
    required this.lamps,
  });

  /// Partidas que valieron.
  final int partidas;
  final int steps;
  final int espigas;
  final int talentos;
  final int lamps;
}

/// Las respuestas sin conexión de una partida de preguntas, hasta que se
/// mandan al servidor. Si la partida sigue después de mandarlas, lo nuevo va
/// en otro tramo (otro id), así nunca se reusa un id ya recibido.
class _TramoSinConexion {
  _TramoSinConexion({
    required this.playId,
    required this.kind,
    required this.clientId,
    required this.inicio,
  });

  final int playId;
  final String kind;
  final String clientId;
  final DateTime inicio;
  final respuestas = <Map<String, int>>[];
  DateTime ultima = DateTime.now();

  PartidaPendiente comoPendiente() {
    ultima = DateTime.now();
    return PartidaPendiente(
      id: clientId,
      kind: kind,
      startedAt: inicio,
      finishedAt: ultima,
      // Si empezó con conexión, el servidor termina esa misma partida.
      data: {
        'respuestas': [...respuestas],
        if (playId > 0) 'play_id': playId,
      },
    );
  }
}

/// Precio del mundo siguiente según las estrellas del mundo terminado. La
/// tabla (porcentajes y precios) viene del servidor: app_config.map.
class PrecioMundo {
  const PrecioMundo({
    required this.costo,
    required this.estrellas,
    required this.posibles,
    required this.gratisPct,
    required this.medioPct,
    required this.precioMedio,
    required this.precioAlto,
  });

  factory PrecioMundo.desde(Map<String, dynamic> d) {
    final t = Map<String, dynamic>.from(d['tabla'] as Map? ?? const {});
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    return PrecioMundo(
      costo: n(d['cost']),
      estrellas: n(d['estrellas']),
      posibles: n(d['posibles']),
      gratisPct: n(t['gratis_pct']),
      medioPct: n(t['medio_pct']),
      precioMedio: n(t['precio_medio']),
      precioAlto: n(t['precio_alto']),
    );
  }

  final int costo;
  final int estrellas;
  final int posibles;
  final int gratisPct;
  final int medioPct;
  final int precioMedio;
  final int precioAlto;

  /// Qué fila de la tabla toca: 3 (gratis), 2 (precio medio) o 1 (alto).
  int get fila => costo == 0 ? 3 : (costo == precioMedio ? 2 : 1);
}
