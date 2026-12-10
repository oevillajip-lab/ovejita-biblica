import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/ui/numeros.dart';
import 'package:ovejita_biblica/games/comun/marcador.dart';

void main() {
  final m = Marcador.instancia;
  tearDown(m.soltar);

  test('suma lo que vale cada cosa y lo que no vale no suma', () {
    m.empezar('bloques', {'pieza': 10, 'fila': 100});
    m
      ..sumar('pieza')
      ..sumar('pieza')
      ..sumar('fila', 3)
      ..sumar('inventado', 50);
    expect(m.puntos, 2 * 10 + 3 * 100);
    final r = m.cerrar();
    expect(r.conteo, {'pieza': 2, 'fila': 3, 'inventado': 50});
    expect(r.puntos, 320);
    expect(m.activo, isFalse);
  });

  test('sin partida (desafío o parada) no cuenta nada', () {
    m.sumar('pieza');
    expect(m.conteo, isEmpty);
  });

  test('los puntos grandes se leen enteros, sin ceros adelante', () {
    expect(numeroCompleto(0), '0');
    expect(numeroCompleto(1250), '1.250');
    expect(numeroCompleto(12345678), '12.345.678');
  });

  test('el reloj de la partida', () {
    expect(relojDe(const Duration(seconds: 65)), '1:05');
    expect(
      relojDe(const Duration(hours: 1, minutes: 2, seconds: 5)),
      '1:02:05',
    );
  });
}
