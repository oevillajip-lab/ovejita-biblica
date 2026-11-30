import 'package:flutter_test/flutter_test.dart';

import 'package:ovejita_biblica/core/offline/lamparas.dart';

/// Reloj de prueba: [arranque] = segundos desde que se prendió el teléfono
/// al abrir el juego; [abierto] avanza a mano.
class _Reloj {
  _Reloj({this.arranque = 1000});
  double? arranque;
  int abierto = 0;
  RelojSeguro get reloj =>
      RelojSeguro(leerArranque: () => arranque, abierto: () => abierto);
}

void main() {
  test('se recargan con el tiempo y no pasan del máximo', () {
    final t = _Reloj();
    final l = Lamparas(reloj: t.reloj)..delServidor(2, 1800);
    expect(l.cantidad, 2);
    t.abierto = 1800;
    expect(l.cantidad, 3);
    t.abierto = 100000;
    expect(l.cantidad, 5);
    expect(l.proxima, isNull);
  });

  test('gastar resta una y el avance hacia la próxima se conserva', () {
    final t = _Reloj();
    final l = Lamparas(reloj: t.reloj)..delServidor(2, 1800);
    t.abierto = 2400; // una recargada + 10 min hacia la siguiente
    expect(l.cantidad, 3);
    expect(l.gastar(), isTrue);
    expect(l.cantidad, 2);
    expect(l.proxima, 1200);
  });

  test('sin Lámparas no se puede jugar hasta que se recarga', () {
    final t = _Reloj();
    final l = Lamparas(reloj: t.reloj)..delServidor(1, 1800);
    expect(l.gastar(), isTrue);
    expect(l.gastar(), isFalse);
    t.abierto = 1799;
    expect(l.gastar(), isFalse);
    t.abierto = 1800;
    expect(l.gastar(), isTrue);
  });

  test('cambiar la hora del teléfono no da Lámparas', () {
    // La cuenta no usa la hora del sistema: solo el reloj seguro.
    final t = _Reloj();
    final l = Lamparas(reloj: t.reloj)..delServidor(0, 1800);
    final guardado = l.guardar();
    // Se cierra el juego, se adelanta la hora un día y se abre enseguida:
    // el reloj seguro solo pasó 5 segundos.
    final t2 = _Reloj(arranque: 1005);
    final l2 = Lamparas(reloj: t2.reloj)..restaurar(guardado);
    expect(l2.cantidad, 0);
    expect(l2.gastar(), isFalse);
  });

  test('cerrar y abrir el juego no las rellena; el tiempo real sí cuenta', () {
    final t = _Reloj();
    final l = Lamparas(reloj: t.reloj)..delServidor(1, 1800);
    l.gastar();
    final guardado = l.guardar();
    expect(
      Lamparas(reloj: _Reloj(arranque: 1000).reloj)..restaurar(guardado),
      predicate<Lamparas>((x) => x.cantidad == 0),
    );
    // Una hora después (mismo encendido): 2 recargadas.
    final despues = Lamparas(reloj: _Reloj(arranque: 4600).reloj)
      ..restaurar(guardado);
    expect(despues.cantidad, 2);
  });

  test('si el teléfono se reinició, cuenta solo desde el reinicio', () {
    final t = _Reloj(arranque: 50000);
    final l = Lamparas(reloj: t.reloj)..delServidor(0, 1800);
    final guardado = l.guardar();
    // Reiniciado hace 10 minutos: nunca cuenta de más.
    final l2 = Lamparas(reloj: _Reloj(arranque: 600).reloj)
      ..restaurar(guardado);
    expect(l2.cantidad, 0);
    expect(l2.proxima, 1200);
  });

  test('sin reloj del teléfono solo cuenta con el juego abierto', () {
    final l = Lamparas(reloj: _Reloj(arranque: 1000).reloj)
      ..delServidor(0, 1800);
    final guardado = l.guardar();
    final t = _Reloj(arranque: null);
    final l2 = Lamparas(reloj: t.reloj)..restaurar(guardado);
    expect(l2.cantidad, 0);
    t.abierto = 1800;
    expect(l2.cantidad, 1);
  });
}
