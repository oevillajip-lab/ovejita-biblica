import 'dart:async';

import 'package:flutter/services.dart';

/// Vibración del teléfono en los juegos: solo con golpes, caídas y errores
/// (al juntar algo bueno, como espigas o estrellas, no vibra). Respeta el
/// ajuste «Vibración».
abstract final class Vibrar {
  /// Si está encendida (lo conecta la app con el ajuste).
  static bool Function() encendida = () => true;

  /// Toque suave: una pieza que cae, algo que no correspondía, una roca que
  /// golpea el piso.
  static void suave() {
    if (encendida()) unawaited(HapticFeedback.lightImpact());
  }

  /// Golpe: algo le pega a la ovejita.
  static void golpe() {
    if (encendida()) unawaited(HapticFeedback.mediumImpact());
  }

  /// Temblor fuerte: el pisotón del gigante.
  static void fuerte() {
    if (!encendida()) return;
    unawaited(HapticFeedback.heavyImpact());
    unawaited(
      Future<void>.delayed(
        const Duration(milliseconds: 120),
        HapticFeedback.heavyImpact,
      ),
    );
  }
}
