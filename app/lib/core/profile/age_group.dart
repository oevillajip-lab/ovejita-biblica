import '../interfaz/interfaz.dart';

/// Rangos de edad. Definen el contenido, los juegos y el estilo de la app.
/// Los valores coinciden con el tipo `age_group` de la base de datos.
enum AgeGroup {
  kids3to6('kids_3_6'),
  kids7to11('kids_7_11'),
  teens12to17('teens_12_17'),
  adults('adults');

  const AgeGroup(this.dbValue);

  /// Valor guardado en Supabase.
  final String dbValue;

  /// Texto para mostrar al usuario.
  String get label => switch (this) {
    kids3to6 => Interfaz.t('profile.age_group.de_3_a_6_anos', 'De 3 a 6 años'),
    kids7to11 => Interfaz.t(
      'profile.age_group.de_7_a_11_anos',
      'De 7 a 11 años',
    ),
    teens12to17 => Interfaz.t(
      'profile.age_group.de_12_a_17_anos',
      'De 12 a 17 años',
    ),
    adults => Interfaz.t('profile.age_group.desde_18_anos', 'Desde 18 años'),
  };

  /// Los perfiles de niños usan la tipografía y los botones infantiles.
  bool get isKid => this == kids3to6 || this == kids7to11;

  /// De 3 a 6 años: sin lectura, solo juegos con dibujos (sin trivia).
  bool get readsText => this != kids3to6;

  /// Para ganar Lámparas: desde 12 años se lee un capítulo; hasta 11, se
  /// mira una historia contada por la ovejita.
  bool get leeBiblia => !isKid;

  /// Partida en el servidor: hay dos, niños (3 a 11) y mayores (desde 12).
  /// Cambiar dentro del mismo grupo no cambia nada; cada partida tiene sus
  /// propios puntos, mapa, misiones, Biblia e historias, y nunca se borra.
  String get saveSlot => isKid ? 'ninos' : 'adultos';

  static AgeGroup fromDb(String value) => AgeGroup.values.firstWhere(
    (g) => g.dbValue == value,
    orElse: () => adults,
  );
}
