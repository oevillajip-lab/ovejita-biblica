import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/servidor/red.dart';

void main() {
  test('los tiempos de la señal vienen del servidor, dentro de un rango', () {
    final red = Red.instancia;
    red.configurar({'espera_ms': 2500, 'reintento_min': 10});
    expect(red.espera, const Duration(milliseconds: 2500));
    expect(red.reintento, const Duration(minutes: 10));
    // Valores raros: no se espera ni muy poco ni demasiado.
    red.configurar({'espera_ms': 10, 'reintento_min': 9999});
    expect(red.espera, const Duration(seconds: 1));
    expect(red.reintento, const Duration(hours: 1));
    // Sin datos queda lo que había.
    red.configurar(const {});
    expect(red.espera, const Duration(seconds: 1));
    red.configurar({'espera_ms': 3000, 'reintento_min': 5});
  });

  test('renovar la sesión tiene su propio margen', () {
    final red = Red.instancia;
    expect(red.limiteDe('auth'), greaterThan(red.limite));
    expect(red.limiteDe('ranking_juego'), red.limite);
  });

  test('«sin conexión» solo si el servidor no contestó', () {
    // Con red y sin respuesta: señal mala (no se mira cada 30 s).
    expect(Red.sinRespuesta(hayRed: true), EstadoRed.mala);
    expect(Red.sinRespuesta(hayRed: false), EstadoRed.sin);
  });
}
