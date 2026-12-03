import 'app_style.dart';

/// Tipografías oficiales. Roboto para jóvenes y adultos, Fredoka para niños.
/// Nunca Comic Sans.
abstract final class AppTypography {
  static const adultFamily = 'Roboto';
  static const kidsFamily = 'Fredoka';

  /// La letra va con el estilo del tema: redondita en el colorido.
  static String familyFor(AppStyle estilo) =>
      estilo == AppStyle.playful ? kidsFamily : adultFamily;
}
