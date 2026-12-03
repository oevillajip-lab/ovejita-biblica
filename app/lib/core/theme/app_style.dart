import 'package:material_ui/material_ui.dart';

/// Los dos estilos visuales de la app. Cuál se usa lo decide el tema que
/// elige el jugador (core/theme/temas.dart), no la edad.
enum AppStyle {
  /// Colorido: botones gruesos con contorno, cielo y pasto (el de niños,
  /// que viene puesto para todos).
  playful,

  /// Liso y fino: fondo de un color, bordes y detalles finos.
  minimal,
}

/// Colores del estilo colorido (niños). Deben coincidir con design/tokens.json.
abstract final class PlayfulColors {
  static const skyTop = Color(0xFF7FCBEF);
  static const skyBottom = Color(0xFFCDEFFC);
  static const grass = Color(0xFF7CC95A);
  static const grassDark = Color(0xFF52A83E);
  static const outline = Color(0xFF2E2A28);
  static const yellow = Color(0xFFFFC93C);
  static const orange = Color(0xFFFF9F43);
  static const blue = Color(0xFF4DB6EA);
  static const red = Color(0xFFF2645A);
  static const green = Color(0xFF6BCB4B);
  static const purple = Color(0xFFA87BF0);

  /// Colores que se reparten entre botones y tarjetas de juegos.
  static const cycle = [blue, yellow, orange, green, purple, red];
}

/// Extensión del tema con el estilo activo, para que cualquier widget sepa
/// si dibujarse colorido o minimalista.
class AppStyleData extends ThemeExtension<AppStyleData> {
  const AppStyleData(this.style);

  final AppStyle style;

  bool get isPlayful => style == AppStyle.playful;

  static AppStyleData of(BuildContext context) =>
      Theme.of(context).extension<AppStyleData>() ??
      const AppStyleData(AppStyle.minimal);

  @override
  AppStyleData copyWith({AppStyle? style}) => AppStyleData(style ?? this.style);

  @override
  AppStyleData lerp(AppStyleData? other, double t) =>
      t < 0.5 ? this : (other ?? this);
}
