import 'package:material_ui/material_ui.dart';

/// Paleta oficial. Debe coincidir con design/tokens.json.
abstract final class AppColors {
  static const background = Color(0xFFFFFFFF);

  /// Tarjetas y campos: blanco pleno (el destacado se nota por el borde).
  static const surface = Color(0xFFFFFFFF);

  /// Dorado de oro pulido para textos, íconos y bordes.
  static const gold = Color(0xFFC49A2C);

  /// Bordes finos de tarjetas y botones: dorado brillante.
  static const goldSoft = Color(0xFFDDB955);

  /// Relleno apagado (botón deshabilitado, fondos de barras).
  static const apagado = Color(0xFFE9E5DC);

  /// Oro pulido: brillo en diagonal para bordes de botones y destacados.
  static const oroPulido = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFA77B1F),
      Color(0xFFF7E08A),
      Color(0xFFC9A03A),
      Color(0xFFFBEBA6),
      Color(0xFFB58A27),
    ],
    stops: [0, 0.3, 0.55, 0.75, 1],
  );
  static const textPrimary = Color(0xFF2B2B2B);
  static const textSecondary = Color(0xFF6B6B6B);
  static const success = Color(0xFF5BAE7A);
  static const error = Color(0xFFE07A6B);
}
