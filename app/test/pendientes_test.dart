import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/features/rebano/pendientes.dart';

void main() {
  test('lo que se hace se ve al instante y avisa a las pantallas', () {
    final p = Pendientes.instancia;
    var avisos = 0;
    void escuchar() => avisos++;
    p.addListener(escuchar);
    p.avisosTodosLeidos();
    expect(p.avisos, 0);
    p.retoDiaHecho();
    expect(p.sinLeer.retoDia, isFalse);
    p.mensajesLeidos(rebano: true);
    expect(p.sinLeer.rebano, 0);
    // Nunca baja de cero.
    p.avisosLeidos(5);
    expect(p.avisos, 0);
    expect(avisos, 4);
    p.removeListener(escuchar);
  });

  test('copiar cambia solo lo pedido', () {
    const s = SinLeer(rebano: 3, amigos: 2, retoDia: true);
    final c = s.copiar(rebano: 0);
    expect(c.rebano, 0);
    expect(c.amigos, 2);
    expect(c.retoDia, isTrue);
  });
}
