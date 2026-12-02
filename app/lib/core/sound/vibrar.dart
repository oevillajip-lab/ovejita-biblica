import 'dart:async';

import 'package:flutter/services.dart';

/// Vibración del teléfono en los juegos: solo con golpes, caídas y errores
/// (al juntar algo bueno, como espigas o estrellas, no vibra). Respeta el
/// ajuste «Vibración».
///
/// Usa el vibrador del teléfono (MainActivity, canal `ovi/vibrar`): la
/// «respuesta táctil» del sistema no vibra en muchos teléfonos cuando está
/// apagada en sus ajustes. Donde no hay vibrador propio (pruebas, otras
/// plataformas) usa la respuesta táctil.
abstract final class Vibrar {
  /// Si está encendida (lo conecta la app con el ajuste).
  static bool Function() encendida = () => true;

  static const _canal = MethodChannel('ovi/vibrar');

  /// Toque suave: una pieza que cae, algo que no correspondía, una roca que
  /// golpea el piso.
  static void suave() =>
      _vibrar(const [30], const [110], HapticFeedback.lightImpact);

  /// Golpe: algo le pega a la ovejita.
  static void golpe() =>
      _vibrar(const [70], const [210], HapticFeedback.mediumImpact);

  /// Temblor fuerte: el pisotón del gigante.
  static void fuerte() => _vibrar(
    const [140, 70, 220],
    const [255, 255],
    HapticFeedback.heavyImpact,
  );

  /// [tiempos]: vibra, pausa, vibra… en ms; [fuerzas]: 1 a 255 por tramo.
  static void _vibrar(
    List<int> tiempos,
    List<int> fuerzas,
    Future<void> Function() tactil,
  ) {
    if (!encendida()) return;
    unawaited(_enviar(tiempos, fuerzas, tactil));
  }

  static Future<void> _enviar(
    List<int> tiempos,
    List<int> fuerzas,
    Future<void> Function() tactil,
  ) async {
    try {
      final hecho = await _canal.invokeMethod<bool>('vibrar', {
        'tiempos': tiempos,
        'fuerzas': fuerzas,
      });
      if (hecho == true) return;
    } on MissingPluginException {
      // Sin vibrador propio (pruebas u otra plataforma): respuesta táctil.
    } on PlatformException {
      // El teléfono no dejó usar el vibrador: respuesta táctil.
    }
    await tactil();
  }
}
