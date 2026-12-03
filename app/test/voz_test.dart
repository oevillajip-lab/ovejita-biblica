import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/sound/voz.dart';

void main() {
  test('lo corto se lee de una vez', () {
    expect(Voz.partes('Hola, soy Ovi.'), ['Hola, soy Ovi.']);
    expect(Voz.partes('   '), isEmpty);
  });

  test('un capítulo largo se lee en partes, cortando en las oraciones', () {
    final oracion = 'En el principio creó Dios los cielos y la tierra. ';
    final capitulo = oracion * 200;
    final partes = Voz.partes(capitulo);
    expect(partes.length, greaterThan(1));
    for (final p in partes) {
      expect(p.length, lessThanOrEqualTo(3000));
      expect(p.trim().endsWith('.'), isTrue);
    }
    expect(partes.join(' ').replaceAll(RegExp(r'\s+'), ' '), capitulo.trim());
  });

  test('una oración larguísima sin puntos se corta por palabras', () {
    final larga = List.filled(1200, 'palabra').join(' ');
    final partes = Voz.partes(larga);
    expect(partes.every((p) => p.length <= 3000), isTrue);
    expect(partes.join(' '), larga);
  });
}
