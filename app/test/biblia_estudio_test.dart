import 'package:flutter_test/flutter_test.dart';

import 'package:ovejita_biblica/features/bible/estudio/marca.dart';

void main() {
  final ahora = DateTime(2026, 12, 2);

  test('una marca sin color, favorito ni nota está vacía (se quita)', () {
    final m = MarcaBiblia(
      libro: 'JHN',
      capitulo: 3,
      versiculo: 16,
      actualizada: ahora,
    );
    expect(m.vacia, isTrue);
    expect(m.con(color: () => 'verde').vacia, isFalse);
    expect(m.con(favorito: true).vacia, isFalse);
    expect(m.con(nota: '  ').vacia, isTrue);
    expect(m.con(nota: 'Amor').vacia, isFalse);
    expect(m.clave, 'JHN:3:16');
  });

  test('cambiar una cosa no borra las otras', () {
    final m = MarcaBiblia(
      libro: 'PSA',
      capitulo: 23,
      versiculo: 0,
      color: 'rosa',
      favorito: true,
      nota: 'El Señor es mi pastor',
      actualizada: ahora,
    );
    final sinColor = m.con(color: () => null);
    expect(sinColor.color, isNull);
    expect(sinColor.favorito, isTrue);
    expect(sinColor.nota, 'El Señor es mi pastor');
    expect(m.esCapitulo, isTrue);
  });

  test('ida y vuelta por JSON (copia en el teléfono)', () {
    final m = MarcaBiblia(
      libro: 'GEN',
      capitulo: 1,
      versiculo: 1,
      color: 'amarillo',
      favorito: true,
      nota: 'Principio',
      actualizada: ahora,
    );
    final otra = MarcaBiblia.desdeJson(m.aJson());
    expect(otra.clave, m.clave);
    expect(otra.color, 'amarillo');
    expect(otra.favorito, isTrue);
    expect(otra.nota, 'Principio');
  });

  test('un color que ya no existe se ve con el primero', () {
    expect(ColorMarcador.de(null), isNull);
    expect(ColorMarcador.de('verde')!.id, 'verde');
    expect(ColorMarcador.de('naranja_viejo')!.id, ColorMarcador.todos.first.id);
  });
}
