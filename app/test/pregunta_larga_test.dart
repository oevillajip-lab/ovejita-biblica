import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/games/trivia/pregunta_larga.dart';

/// Con la ovejita al lado, a la pregunta le queda media pantalla. Una
/// pregunta larga ahí se parte en una docena de renglones y empuja las
/// respuestas fuera de la vista, así que se lleva el ancho completo.
void main() {
  test('una pregunta corta se queda al lado de la ovejita', () {
    expect(preguntaLarga('¿Quién construyó el arca?'), isFalse);
  });

  test('una pregunta larga se lleva el ancho completo', () {
    const larga =
        '¿De qué libro de la Biblia es esto? «Y todos los que estaban '
        'sentados en el concilio miraban atentamente a Esteban, y su rostro '
        'brillaba como el rostro de un ángel.»';
    expect(preguntaLarga(larga), isTrue);
  });

  test('las preguntas con versículo adentro siempre son largas', () {
    // Es la forma de las preguntas automáticas del banco: no hay ninguna
    // que entre cómoda en media pantalla.
    const conVersiculo =
        '¿De qué libro de la Biblia es esto? «En el principio creó Dios '
        'los cielos y la tierra.»';
    expect(preguntaLarga(conVersiculo), isTrue);
  });

  test('justo en el límite todavía entra al lado', () {
    expect(preguntaLarga('a' * largoPregunta), isFalse);
    expect(preguntaLarga('a' * (largoPregunta + 1)), isTrue);
  });
}
