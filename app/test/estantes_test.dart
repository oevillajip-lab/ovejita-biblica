import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/accessories/accessory_catalog.dart';
import 'package:ovejita_biblica/core/accessories/estantes.dart';

Accessory _a(String id, String lugar, {int? precio, int? cols, int? filas}) =>
    Accessory(
      id: id,
      name: id,
      slot: lugar,
      image: 'x.png',
      width: 1,
      height: 1,
      x: 0,
      y: 0,
      w: 1,
      datos: {
        'precio': ?precio,
        if (cols != null) 'lugares': {'columnas': cols, 'filas': filas},
      },
    );

void main() {
  final catalog = AccessoryCatalog(
    [
      AccessorySlot.desdeJson({
        'id': 'estante',
        'nombre': 'E',
        'modo': 'estante',
      }),
      AccessorySlot.desdeJson({
        'id': 'tesoro',
        'nombre': 'T',
        'modo': 'tesoro',
      }),
    ],
    [
      _a('grande', 'estante', precio: 400, cols: 3, filas: 2),
      _a('chico', 'estante', precio: 35, cols: 2, filas: 1),
      _a('lampara', 'tesoro'),
      _a('olivo', 'tesoro'),
      _a('arpa', 'tesoro'),
    ],
  );

  test(
    'los estantes van del más barato al más caro (el ícono es el último)',
    () {
      final p = Estantes.propios(catalog, {
        'grande': 1,
        'chico': 1,
        'olivo': 1,
      });
      expect(p.map((e) => e.id), ['chico', 'grande']);
    },
  );

  test('las claves viejas pasan a la nueva y estante = el más caro', () {
    final p = Estantes.propios(catalog, {'grande': 1, 'chico': 1});
    final n = Estantes.normalizar({
      'estante': 'chico',
      'tesoro:0': 'lampara',
      'tesoro:5': 'olivo', // el chico no tiene lugar 5: sale
      'cabeza': 'gorro',
    }, p);
    expect(n, {
      'cabeza': 'gorro',
      'tesoro:chico:0': 'lampara',
      'estante': 'grande',
    });
  });

  test('sin estantes no quedan tesoros puestos', () {
    expect(Estantes.normalizar({'tesoro:0': 'lampara'}, const []), isEmpty);
  });

  test('el lugar libre sigue en la hoja siguiente', () {
    final p = Estantes.propios(catalog, {'grande': 1, 'chico': 1});
    final puestos = {'tesoro:chico:0': 'lampara', 'tesoro:chico:1': 'olivo'};
    expect(Estantes.libre(p, puestos), (estante: 'grande', lugar: 0));
  });

  test('en la ovejita de otro se ven sus estantes con tesoros', () {
    final o = Estantes.deOtro(catalog, {
      'estante': 'grande',
      'tesoro:chico:1': 'arpa',
    });
    expect(o.map((e) => e.id), ['chico', 'grande']);
    expect(Estantes.cuantos({'tesoro:chico:1': 'arpa', 'cabeza': 'x'}), 1);
  });
}
