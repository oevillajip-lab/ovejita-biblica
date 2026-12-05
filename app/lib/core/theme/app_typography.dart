import 'app_style.dart';
import '../interfaz/interfaz.dart';

/// Tipografías oficiales. Roboto para jóvenes y adultos, Fredoka para niños.
/// Nunca Comic Sans.
abstract final class AppTypography {
  static final adultFamily = Interfaz.t(
    'theme.app_typography.roboto',
    'Roboto',
  );
  static final kidsFamily = Interfaz.t(
    'theme.app_typography.fredoka',
    'Fredoka',
  );

  /// La letra va con el estilo del tema: redondita en el colorido.
  static String familyFor(AppStyle estilo) =>
      estilo == AppStyle.playful ? kidsFamily : adultFamily;
}
