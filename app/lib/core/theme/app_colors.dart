import 'package:material_ui/material_ui.dart';

/// Paleta activa. Arranca con la clásica (blanco y dorado, igual que
/// design/tokens.json) y cambia con el tema que elige el jugador
/// (core/theme/temas.dart): por eso los colores del tema no son `const`.
abstract final class AppColors {
  /// Fondo de las pantallas.
  static Color background = const Color(0xFFFFFFFF);

  /// Tarjetas y campos (el destacado se nota por el borde).
  static Color surface = const Color(0xFFFFFFFF);

  /// Color de detalle: textos, íconos y bordes destacados (dorado en el
  /// tema clásico).
  static Color gold = const Color(0xFFC49A2C);

  /// Bordes finos de tarjetas y botones.
  static Color goldSoft = const Color(0xFFDDB955);

  /// Relleno apagado (botón deshabilitado, fondos de barras).
  static Color apagado = const Color(0xFFE9E5DC);

  static Color textPrimary = const Color(0xFF2B2B2B);
  static Color textSecondary = const Color(0xFF6B6B6B);

  /// Brillo en diagonal para bordes de botones y destacados: oro pulido en
  /// el tema clásico; en los demás, el color de detalle con brillo.
  static LinearGradient get oroPulido {
    if (gold == const Color(0xFFC49A2C)) return _oroClasico;
    final claro = Color.lerp(gold, Colors.white, 0.55)!;
    final oscuro = Color.lerp(gold, Colors.black, 0.18)!;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [oscuro, claro, gold, claro, oscuro],
      stops: const [0, 0.3, 0.55, 0.75, 1],
    );
  }

  static const _oroClasico = LinearGradient(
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

  static const success = Color(0xFF5BAE7A);
  static const error = Color(0xFFE07A6B);
}
