import 'package:flutter_test/flutter_test.dart';

import 'package:ovejita_biblica/features/desafio/desafio_repository.dart';

void main() {
  test('cada juego se reconoce por su id y sabe si es minijuego', () {
    for (final j in JuegoDesafio.values) {
      expect(JuegoDesafio.desdeId(j.id), j);
    }
    expect(JuegoDesafio.desdeId('otro'), JuegoDesafio.trivia);
    expect(JuegoDesafio.trivia.esMinijuego, isFalse);
    expect(JuegoDesafio.girar.esMinijuego, isFalse);
    expect(JuegoDesafio.honda.esMinijuego, isTrue);
    expect(JuegoDesafio.rebano.esMinijuego, isTrue);
  });

  test('tiempos con décimas y minutos', () {
    expect(MarcaVista.tiempoTexto(35240), '35,2 s');
    expect(MarcaVista.tiempoTexto(65300), '1:05,3');
    expect(MarcaVista.tiempoTexto(600000), '10:00,0');
  });

  test('cada minijuego muestra su marca', () {
    MarcaVista m(
      int ms, {
      int puntos = 0,
      int extra = 0,
      bool completo = true,
    }) => MarcaVista({
      'ms': ms,
      'puntos': puntos,
      'extra': extra,
      'completo': completo,
    });
    expect(m(35240).texto(JuegoDesafio.laberinto), '35,2 s');
    expect(
      m(35240, completo: false).texto(JuegoDesafio.memoria),
      'sin terminar',
    );
    expect(
      m(125000, extra: 12).texto(JuegoDesafio.bloques),
      '2:05,0 · 12 líneas',
    );
    expect(m(60000, puntos: 340).texto(JuegoDesafio.honda), '340 puntos');
    expect(m(60000, puntos: 12).texto(JuegoDesafio.rebano), '12 ovejas');
    expect(m(60000, puntos: 1).texto(JuegoDesafio.rebano), '1 oveja');
  });
}
