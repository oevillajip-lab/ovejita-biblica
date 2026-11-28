import '../profile/age_group.dart';

/// Tipografías oficiales. Roboto para jóvenes y adultos, Fredoka para niños.
/// Nunca Comic Sans.
abstract final class AppTypography {
  static const adultFamily = 'Roboto';
  static const kidsFamily = 'Fredoka';

  static String familyFor(AgeGroup group) =>
      group.isKid ? kidsFamily : adultFamily;
}
