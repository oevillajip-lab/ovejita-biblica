import 'package:flutter_test/flutter_test.dart';

import 'package:ovejita_biblica/features/rebano/rebano_datos.dart';

void main() {
  final rangos = RangosRebano([
    {'nombre': 'Redil', 'desde': 0},
    {'nombre': 'Aprisco', 'desde': 50},
    {'nombre': 'Pradera', 'desde': 150},
    {'nombre': 'Valle', 'desde': 400},
    {'nombre': 'Monte Sion', 'desde': 1000},
  ]);

  test('los rangos se leen del servidor en orden', () {
    expect(rangos.de(1)!.nombre, 'Redil');
    expect(rangos.de(5)!.nombre, 'Monte Sion');
    expect(rangos.de(6), isNull);
    expect(rangos.siguiente(5), isNull);
  });

  test('avance hacia el siguiente rango', () {
    expect(rangos.progreso(1, 25), 0.5);
    expect(rangos.progreso(2, 150), 1);
    expect(rangos.progreso(5, 5000), 1);
  });

  test('sin rebaño llegan las invitaciones', () {
    final d = DatosRebano({
      'rebano': null,
      'max_miembros': 20,
      'rangos': const [],
      'invitaciones': [
        {
          'id': 3,
          'nombre': 'Los del Jordán',
          'perlas': 12,
          'rango': 1,
          'miembros': 4,
          'de': 'Ana',
        },
      ],
    });
    expect(d.rebano, isNull);
    expect(d.invitaciones.single.de, 'Ana');
  });
}
