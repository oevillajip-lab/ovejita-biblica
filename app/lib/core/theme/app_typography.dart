import 'app_style.dart';
import '../interfaz/interfaz.dart';

/// Tipografías oficiales. Roboto para jóvenes y adultos, Fredoka para niños.
/// Nunca Comic Sans.
abstract final class AppTypography {
  // Getters, no `static final`: un `static final` se calcula una sola vez,
  // la primera vez que se lee, y queda cacheado. El tema se arma en el
  // primer build, antes de que termine Interfaz.cargar(), así que se
  // quedaba con el texto de fábrica y el servidor no podía cambiar la letra
  // nunca más.
  static String get adultFamily =>
      Interfaz.t('theme.app_typography.roboto', 'Roboto');

  static String get kidsFamily =>
      Interfaz.t('theme.app_typography.fredoka', 'Fredoka');

  /// La letra va con el estilo del tema: redondita en el colorido.
  static String familyFor(AppStyle estilo) =>
      estilo == AppStyle.playful ? kidsFamily : adultFamily;
}
