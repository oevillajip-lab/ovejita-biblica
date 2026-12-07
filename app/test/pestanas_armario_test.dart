import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/accessories/accessory_catalog.dart';

AccessorySlot _s(
  String id,
  String nombre, {
  String? grupo,
  bool visible = true,
}) => AccessorySlot.desdeJson({
  'id': id,
  'nombre': nombre,
  'grupo': ?grupo,
  'visible': visible,
  'texto': 'texto de $id',
});

void main() {
  // Alas, mano y suelo comparten la pestaña «Accesorios»; el resto va solo.
  final catalog = AccessoryCatalog(
    [
      _s('cabeza', 'Gorros'),
      _s('espalda', 'Alas', grupo: 'accesorios'),
      _s('mano', 'En la mano', grupo: 'accesorios'),
      _s('suelo', 'Al lado', grupo: 'accesorios'),
      _s('tesoro', 'Tesoros'),
      _s('oculta', 'No se ve', visible: false),
    ],
    const [],
    const [
      GrupoSecciones('accesorios', 'Accesorios', texto: 'Alas, mano y lado.'),
    ],
  );

  test('las secciones de un grupo caen en una sola pestaña', () {
    expect(catalog.pestanas.map((p) => p.id).toList(), [
      'cabeza',
      'accesorios',
      'tesoro',
    ]);
  });

  test('la pestaña del grupo aparece donde está su primera sección', () {
    // «Accesorios» va segunda porque Alas venía segunda, no al final.
    expect(catalog.pestanas[1].name, 'Accesorios');
    expect(catalog.pestanas[1].secciones, ['espalda', 'mano', 'suelo']);
  });

  test('el nombre y el texto de la pestaña salen del grupo', () {
    final p = catalog.pestanas[1];
    expect(p.name, 'Accesorios');
    expect(p.texto, 'Alas, mano y lado.');
  });

  test('una pestaña de una sola sección toma el nombre de la sección', () {
    final p = catalog.pestanas.first;
    expect(p.name, 'Gorros');
    expect(p.texto, 'texto de cabeza');
    expect(p.secciones, ['cabeza']);
  });

  test('una sección invisible no hace pestaña', () {
    expect(catalog.pestanas.map((p) => p.id), isNot(contains('oculta')));
  });

  test('sin grupos declarados cada sección es su pestaña', () {
    final sin = AccessoryCatalog([
      _s('cabeza', 'Gorros'),
      _s('mano', 'Mano'),
    ], const []);
    expect(sin.pestanas.map((p) => p.id).toList(), ['cabeza', 'mano']);
  });

  test('un grupo sin declarar igual junta, con el id como nombre', () {
    // Si el servidor manda el grupo en las secciones pero se olvida de
    // declararlo, se juntan igual: es mejor eso que una pestaña por lugar.
    final flojo = AccessoryCatalog([
      _s('mano', 'Mano', grupo: 'accesorios'),
      _s('suelo', 'Lado', grupo: 'accesorios'),
    ], const []);
    expect(flojo.pestanas.length, 1);
    expect(flojo.pestanas.first.name, 'accesorios');
    expect(flojo.pestanas.first.secciones, ['mano', 'suelo']);
  });
}
