/// El camino de una zona y los dibujos que se le ponen encima.
///
/// Un mundo se puede armar de dos maneras:
///
/// - **Pintado** (los 17 de siempre): una sola imagen con todo dibujado, y
///   cada parada con su `x` e `y` puestas a mano encima de ella.
/// - **Por capas** (los nuevos): un fondo liso según el tema, el camino que
///   dibuja la app, y los dibujos (árboles, animales, objetos) colocados por
///   datos. Las paradas no llevan `x` ni `y`: se reparten solas a lo largo
///   del camino.
///
/// Lo segundo es lo que deja agregar paradas desde el servidor sin tocar la
/// imagen: una parada más es un renglón más, y cae sobre el camino sola.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Un dibujo suelto sobre el mapa: un árbol, un pozo, una oveja.
///
/// Igual que un accesorio de la ovejita: una imagen, dónde va, qué tamaño
/// tiene y en qué orden se pinta.
class MapIcono {
  const MapIcono({
    required this.imagen,
    required this.x,
    required this.y,
    required this.ancho,
    this.orden = 0,
    this.voltear = false,
  });

  /// Clave de la imagen en los recursos.
  final String imagen;

  /// Centro del dibujo sobre la zona, de 0 a 1.
  final double x;
  final double y;

  /// Ancho del dibujo como parte del ancho de la zona, de 0 a 1.
  final double ancho;

  /// Más alto se pinta después (más adelante). Los de abajo del mapa van
  /// delante de los de arriba, así que el orden normal es por `y`.
  final int orden;

  /// Espejado, para que el mismo árbol no se vea repetido.
  final bool voltear;

  factory MapIcono.fromJson(Map<String, dynamic> j) => MapIcono(
    imagen: j['imagen'] as String,
    x: _entre(j['x'], 0, 1, 0.5),
    y: _entre(j['y'], 0, 1, 0.5),
    // Un dibujo que tapa media pantalla casi seguro es un error de datos.
    ancho: _entre(j['ancho'], 0.01, 0.6, 0.12),
    orden: j['orden'] is num ? (j['orden'] as num).toInt() : 0,
    voltear: j['voltear'] == true,
  );

  /// Lee la lista de dibujos de una zona. Lo que no se entiende se descarta:
  /// un icono mal escrito en el servidor no puede romper el mapa.
  static List<MapIcono> lista(Object? v) => [
    for (final i in (v is List ? v : const []))
      if (i is Map && i['imagen'] is String)
        MapIcono.fromJson(Map<String, dynamic>.from(i)),
  ];
}

/// Mantiene un número adentro de lo razonable aunque el servidor mande
/// cualquier cosa.
double _entre(Object? v, double min, double max, double si) =>
    v is num ? v.toDouble().clamp(min, max) : si;

/// El camino de una zona: los puntos por donde pasa, de 0 a 1.
///
/// Se guarda como `[[x, y], ...]`, igual que la línea del mapa general.
class CaminoZona {
  CaminoZona(this.puntos);

  final List<(double, double)> puntos;

  bool get vale => puntos.length >= 2;

  /// Largo de cada tramo y largo total, para repartir parejo.
  ///
  /// Sin esto las paradas se amontonarían en las curvas cerradas y se
  /// separarían en las rectas largas.
  late final List<double> _tramos = [
    for (var i = 0; i + 1 < puntos.length; i++)
      _distancia(puntos[i], puntos[i + 1]),
  ];
  late final double _largo = _tramos.fold(0.0, (a, b) => a + b);

  static double _distancia((double, double) a, (double, double) b) =>
      math.sqrt(math.pow(b.$1 - a.$1, 2) + math.pow(b.$2 - a.$2, 2));

  /// El punto que está al [t] del recorrido (0 el principio, 1 el final).
  (double, double) en(double t) {
    if (!vale) return (0.5, 0.5);
    if (_largo <= 0) return puntos.first;
    var falta = t.clamp(0.0, 1.0) * _largo;
    for (var i = 0; i < _tramos.length; i++) {
      if (falta <= _tramos[i] || i == _tramos.length - 1) {
        final parte = _tramos[i] <= 0 ? 0.0 : (falta / _tramos[i]).clamp(0, 1);
        final a = puntos[i];
        final b = puntos[i + 1];
        return (a.$1 + (b.$1 - a.$1) * parte, a.$2 + (b.$2 - a.$2) * parte);
      }
      falta -= _tramos[i];
    }
    return puntos.last;
  }

  /// Dónde va cada una de [cuantas] paradas: la primera al principio, la
  /// última al final y el resto repartidas parejo.
  List<(double, double)> repartir(int cuantas) {
    if (cuantas <= 0) return const [];
    if (cuantas == 1) return [en(0.5)];
    return [for (var i = 0; i < cuantas; i++) en(i / (cuantas - 1))];
  }

  /// Lee el camino de una zona. Sin camino o con menos de dos puntos, la
  /// zona se dibuja como siempre (con las `x` e `y` de cada parada).
  static CaminoZona? leer(Object? v) {
    final puntos = <(double, double)>[
      for (final p in (v is List ? v : const []))
        if (p is List && p.length == 2 && p[0] is num && p[1] is num)
          (
            (p[0] as num).toDouble().clamp(0.0, 1.0),
            (p[1] as num).toDouble().clamp(0.0, 1.0),
          ),
    ];
    if (puntos.length < 2) return null;
    return CaminoZona(puntos);
  }
}

/// Dibuja el camino de la zona: una línea de puntitos, como la de los
/// logros, que pasa por debajo de las paradas.
class CaminoPintado extends CustomPainter {
  CaminoPintado({
    required this.camino,
    required this.color,
    this.grosor = 10,
    this.paso = 0.022,
  });

  final CaminoZona camino;
  final Color color;

  /// Diámetro de cada puntito, en pixeles de pantalla.
  final double grosor;

  /// Cada cuánto del recorrido va un puntito. Más chico, más juntos.
  final double paso;

  @override
  void paint(Canvas canvas, Size size) {
    if (!camino.vale) return;
    final pincel = Paint()..color = color;
    final borde = Paint()
      ..color = const Color(0x33000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    // Se recorre por largo, no por punto, para que queden parejos en las
    // curvas y en las rectas.
    for (var t = 0.0; t <= 1.0; t += paso) {
      final (x, y) = camino.en(t);
      final centro = Offset(x * size.width, y * size.height);
      canvas.drawCircle(centro, grosor / 2, pincel);
      canvas.drawCircle(centro, grosor / 2, borde);
    }
  }

  @override
  bool shouldRepaint(CaminoPintado old) =>
      old.camino != camino ||
      old.color != color ||
      old.grosor != grosor ||
      old.paso != paso;
}
