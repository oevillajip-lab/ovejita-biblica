import 'package:flutter_test/flutter_test.dart';

import 'package:ovejita_biblica/core/profile/age_group.dart';
import 'package:ovejita_biblica/features/desafio/liga.dart';

void main() {
  test('con menos de 5 perlas es Pastorcito sin división', () {
    final l = Liga.dePerlas(4);
    expect(l.nombre, 'Pastorcito');
    expect(l.sinDivision, isTrue);
    expect(l.faltan, 1);
    expect(l.siguiente!.nombre, 'Pastorcito Bronce');
  });

  test('cada 5 perlas sube una división', () {
    expect(Liga.dePerlas(5).nombre, 'Pastorcito Bronce');
    expect(Liga.dePerlas(10).nombre, 'Pastorcito Plata');
    expect(Liga.dePerlas(15).nombre, 'Pastorcito Oro');
    expect(Liga.dePerlas(20).nombre, 'Peregrino Bronce');
    expect(Liga.dePerlas(40).nombre, 'Guardián Plata');
    expect(Liga.dePerlas(90).nombre, 'Rey Oro');
  });

  test('Diamante I, II y III, y ahí se queda', () {
    expect(Liga.dePerlas(95).nombre, 'Diamante I');
    expect(Liga.dePerlas(100).nombre, 'Diamante II');
    final max = Liga.dePerlas(105);
    expect(max.nombre, 'Diamante III');
    expect(max.romano, 'III');
    expect(max.esMaxima, isTrue);
    expect(max.faltan, isNull);
    expect(Liga.dePerlas(400).nombre, 'Diamante III');
  });

  test('insignias y comparación de ligas', () {
    expect(Liga.dePerlas(41).insignia, 'assets/insignias/guardian-plata.png');
    expect(Liga.dePerlas(96).insignia, 'assets/insignias/diamante.png');
    expect(Liga.dePerlas(18).ligaIndex, 0);
    expect(Liga.dePerlas(21).ligaIndex, 1);
    expect(Liga.dePerlas(7).faltan, 3);
    expect(Liga.dePerlas(7).progreso, closeTo(0.4, 1e-9));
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
