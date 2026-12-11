import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/config/entrada_juego.dart';

void main() {
  test('de fábrica: nivel, lámpara y récord en una fila', () {
    const e = EntradaJuego.defaults;
    expect(e.fichas, ['nivel', 'lampara', 'record']);
    expect(e.enFila, isTrue);
    expect(e.rankingVertical, isTrue);
  });

  test(
    'el servidor elige fichas, orden y tamaño; lo desconocido se ignora',
    () {
      final e = EntradaJuego.fromJson({
        'fichas': ['record', 'nada', 'nivel'],
        'en_fila': false,
        'letra': 50,
        'espacio': -3,
        'ranking_vertical': false,
      });
      expect(e.fichas, ['record', 'nivel']);
      expect(e.enFila, isFalse);
      expect(e.letra, 22);
      expect(e.espacio, 0);
      expect(e.rankingVertical, isFalse);
    },
  );

  test('sin datos válidos quedan los de fábrica', () {
    final e = EntradaJuego.fromJson({'fichas': 'x', 'letra': 'grande'});
    expect(e.fichas, EntradaJuego.defaults.fichas);
    expect(e.letra, EntradaJuego.defaults.letra);
  });
}
