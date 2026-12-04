import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/features/adventure/adventure_map.dart';

const _mapa = '../contenido/recursos/assets/mapa/mapa.json';

void main() {
  test('íconos y zoom máximo se leen del mapa', () {
    final v = MapOverview.fromJson({
      'imagen': 'assets/mapa/general.webp',
      'ancho': 4096,
      'alto': 2595,
      'rotulos': <Object>[],
      'zoom_max': 1.8,
      'iconos': [
        {
          'imagen': 'assets/mapa/iconos/templo.png',
          'x': 0.5,
          'y': 0.4,
          'ancho': 0.03,
          'alto': 0.04,
        },
        {'imagen': 'falta-tamaño.png', 'x': 0.1, 'y': 0.1},
      ],
    });
    expect(v.zoomMax, 1.8);
    expect(v.iconos, hasLength(1));
    expect(v.iconos.single.ancla, 0.75);
  });

  test('sin datos: zoom máximo ×2 y sin íconos', () {
    final v = MapOverview.fromJson({
      'imagen': 'a.webp',
      'ancho': 10,
      'alto': 10,
      'rotulos': <Object>[],
      'zoom_max': 9,
    });
    expect(v.zoomMax, 4.0);
    expect(v.iconos, isEmpty);
    expect(
      MapOverview.fromJson({
        'imagen': 'a.webp',
        'ancho': 10,
        'alto': 10,
        'rotulos': <Object>[],
      }).zoomMax,
      2.0,
    );
  });

  test('cada ícono que nombra mapa.json existe', () {
    final j = jsonDecode(File(_mapa).readAsStringSync()) as Map;
    for (final m in (j['mapas'] as Map).values) {
      for (final i in ((m as Map)['iconos'] as List?) ?? const []) {
        final img = (i as Map)['imagen'] as String;
        expect(
          File('../contenido/recursos/$img').existsSync(),
          isTrue,
          reason: img,
        );
      }
    }
  });
}
