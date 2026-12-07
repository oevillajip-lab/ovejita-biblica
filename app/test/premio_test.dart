import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/premios/premio.dart';
import 'package:ovejita_biblica/features/achievements/logros_datos.dart';

/// Un premio llega del servidor como número (talentos, lo de antes) o como
/// objeto con talentos, espigas, lámparas y accesorios.
void main() {
  test('un número suelto son talentos', () {
    final p = Premio.desdeJson(5);
    expect(p.talentos, 5);
    expect(p.accesorios, isEmpty);
  });

  test('el objeto trae todo, y lo que no es premio se ignora', () {
    final p = Premio.desdeJson({
      'espigas': 10,
      'lamparas': 1,
      'accesorio': 'turbante-dorado',
      'accesorios': ['gafas-rojas', 3],
      'raro': true,
    });
    expect(p.talentos, 0);
    expect(p.espigas, 10);
    expect(p.lamparas, 1);
    expect(p.accesorios, ['turbante-dorado', 'gafas-rojas']);
  });

  test('un logro con premio de objeto no rompe la pantalla', () {
    final l = Logro.fromJson({
      'id': 'a',
      'premio': {'talentos': 3, 'accesorio': 'gorro'},
    });
    expect(l.premio, 3);
    expect(l.regalo.accesorios, ['gorro']);
  });

  test('sin premio, vacío', () {
    expect(Premio.desdeJson(null).vacio, isTrue);
  });
}
