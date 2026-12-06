import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/features/stop_games/nota_parada.dart';

/// La copia en el teléfono de la regla del servidor tiene que dar lo mismo
/// que `_parada_nota` (ver `supabase/pruebas/prueba_aprobar_parada.sql`).
void main() {
  test('todo perfecto son 3 estrellas', () {
    expect(
      notaDeLaParada(const [
        {'j': 'trivia', 'e': 3},
        {'j': 'ordenar', 'e': 3},
      ]),
      3,
    );
  });

  test('el promedio va hacia abajo', () {
    expect(
      notaDeLaParada(const [
        {'j': 'trivia', 'e': 3},
        {'j': 'ordenar', 'e': 2},
      ]),
      2,
    );
  });

  test('una prueba fallada voltea la parada aunque otra salga perfecta', () {
    expect(
      notaDeLaParada(const [
        {'j': 'trivia', 'e': 3},
        {'j': 'ordenar', 'e': 0},
        {'j': 'memoria', 'e': 0},
      ]),
      0,
    );
  });

  test('mirar la historia no tapa una trivia fallada', () {
    expect(
      notaDeLaParada(const [
        {'j': 'historia', 'e': 3},
        {'j': 'trivia', 'e': 0},
      ]),
      0,
    );
  });

  test('una parada que es solo historia se aprueba', () {
    expect(
      notaDeLaParada(const [
        {'j': 'historia', 'e': 3},
      ]),
      1,
    );
  });

  test('justo en el mínimo aprueba', () {
    expect(
      notaDeLaParada(const [
        {'j': 'trivia', 'e': 1},
        {'j': 'ordenar', 'e': 1},
      ]),
      1,
    );
  });

  test('las estrellas vienen recortadas a 0..3', () {
    expect(
      notaDeLaParada(const [
        {'j': 'trivia', 'e': 99},
      ]),
      3,
    );
    expect(
      notaDeLaParada(const [
        {'j': 'trivia', 'e': -5},
      ]),
      0,
    );
  });

  test('sin pruebas no hay nada que aprobar', () {
    expect(notaDeLaParada(const []), minimoEstrellas);
  });
}
