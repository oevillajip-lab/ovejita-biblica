import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/sound/voz.dart';

void main() {
  test('cada mascota puede tener su voz (voz.json → por_personaje)', () {
    final c = VozConfig.desdeJson({
      'por_personaje': {
        'ovejita': {'voz': 3},
        'ovejito': {'voz': 9, 'tono': 0.9, 'nombre': ''},
        'malo': 'x',
      },
    });
    expect(c.porPersonaje['ovejita']!.numero, 3);
    expect(c.porPersonaje['ovejito']!.numero, 9);
    expect(c.porPersonaje['ovejito']!.tono, 0.9);
    expect(c.porPersonaje['ovejito']!.nombre, isNull);
    expect(c.porPersonaje.containsKey('malo'), isFalse);
    expect(VozConfig.desdeJson(const {}).porPersonaje, isEmpty);
  });
}
