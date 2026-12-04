import 'package:flutter_test/flutter_test.dart';

import 'package:ovejita_biblica/core/profile/age_group.dart';
import 'package:ovejita_biblica/features/desafio/liga.dart';

void main() {
  tearDown(() => Liga.umbrales = Liga.umbralesPorDefecto);

  test('con menos de 20 perlas es Pastorcito sin división', () {
    final l = Liga.dePerlas(19);
    expect(l.nombre, 'Pastorcito');
    expect(l.sinDivision, isTrue);
    expect(l.faltan, 1);
    expect(l.siguiente!.nombre, 'Pastorcito Bronce');
  });

  test('la escala de siempre: 20, 50, 100… hasta 3650', () {
    expect(Liga.dePerlas(20).nombre, 'Pastorcito Bronce');
    expect(Liga.dePerlas(50).nombre, 'Pastorcito Plata');
    expect(Liga.dePerlas(100).nombre, 'Pastorcito Oro');
    expect(Liga.dePerlas(180).nombre, 'Peregrino Bronce');
    expect(Liga.dePerlas(2800).nombre, 'Rey Oro');
    expect(Liga.dePerlas(3050).nombre, 'Diamante I');
    final max = Liga.dePerlas(3650);
    expect(max.nombre, 'Diamante III');
    expect(max.romano, 'III');
    expect(max.esMaxima, isTrue);
    expect(max.faltan, isNull);
    expect(Liga.dePerlas(99999).nombre, 'Diamante III');
  });

  test('insignias, avance y comparación', () {
    expect(Liga.dePerlas(650).insignia, 'assets/insignias/guardian-plata.png');
    expect(Liga.dePerlas(3100).insignia, 'assets/insignias/diamante.png');
    expect(Liga.dePerlas(100).ligaIndex, 0);
    expect(Liga.dePerlas(180).ligaIndex, 1);
    expect(Liga.dePerlas(35).faltan, 15);
    expect(Liga.dePerlas(35).progreso, closeTo(0.5, 1e-9));
  });

  test('el servidor cambia la escala y los nombres; lo roto se ignora', () {
    Liga.configurar({
      'umbrales': [for (var i = 1; i <= 21; i++) i * 10],
      'divisiones': ['Uno', 'Dos', 'Tres'],
    });
    expect(Liga.dePerlas(10).nombre, 'Pastorcito Uno');
    Liga.configurar({
      'umbrales': [5, 3],
    });
    expect(Liga.umbrales.length, 21);
    Liga.divisiones = const ['Bronce', 'Plata', 'Oro'];
  });

  test('hasta 11 años es Corderitos y desde 12 Valientes', () {
    expect(GrupoLiga.de(AgeGroup.kids3to6), GrupoLiga.corderitos);
    expect(GrupoLiga.de(AgeGroup.kids7to11), GrupoLiga.corderitos);
    expect(GrupoLiga.de(AgeGroup.teens12to17), GrupoLiga.valientes);
    expect(GrupoLiga.de(AgeGroup.adults), GrupoLiga.valientes);
    expect(GrupoLiga.corderitos.nombre, 'Liga de Corderitos');
    expect(GrupoLiga.valientes.nombre, 'Liga de Valientes');
  });
}
