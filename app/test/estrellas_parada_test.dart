import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/features/adventure/adventure_map.dart';

void main() {
  test('las estrellas de las paradas salen de mapa.json', () {
    final todo = EstrellasParada.leer({'tamano': 0.5, 'abajo': 0.1});
    expect(todo.tamano, 0.5);
    expect(todo.abajo, 0.1);
    expect(todo.ver, isTrue);

    // Un mundo corrige solo lo suyo; lo demás viene del mapa entero.
    final zona = MapZone.fromJson({
      'id': 'z',
      'nombre': 'Z',
      'referencia': 'R',
      'ancho': 100,
      'alto': 100,
      'paradas': const [],
      'estrellas_paradas': {'ver': false},
    }, estrellas: todo);
    expect(zona.estrellasParada.ver, isFalse);
    expect(zona.estrellasParada.tamano, 0.5);

    // Valores fuera de rango se acotan.
    expect(EstrellasParada.leer({'tamano': 9}).tamano, 1);
  });
}
