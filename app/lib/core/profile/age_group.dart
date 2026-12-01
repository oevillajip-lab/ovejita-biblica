/// Rangos de edad. Definen el contenido, los juegos y el estilo de la app.
/// Los valores coinciden con el tipo `age_group` de la base de datos.
enum AgeGroup {
  kids3to6('kids_3_6', 'De 3 a 6 años'),
  kids7to11('kids_7_11', 'De 7 a 11 años'),
  teens12to17('teens_12_17', 'De 12 a 17 años'),
  adults('adults', 'Desde 18 años');

  const AgeGroup(this.dbValue, this.label);

  /// Valor guardado en Supabase.
  final String dbValue;

  /// Texto para mostrar al usuario.
  final String label;

  /// Los perfiles de niños usan la tipografía y los botones infantiles.
  bool get isKid => this == kids3to6 || this == kids7to11;

  /// De 3 a 6 años: sin lectura, solo juegos con dibujos (sin trivia).
  bool get readsText => this != kids3to6;

  /// Para ganar Lámparas: desde 12 años se lee un capítulo; hasta 11, se
  /// mira una historia contada por la ovejita.
  bool get leeBiblia => !isKid;

  /// Partida en el servidor. Los dos grupos de niños comparten partida;
  /// cada partida tiene sus propios puntos, mapa y misiones.
  String get saveSlot => switch (this) {
    kids3to6 || kids7to11 => 'ninos',
    teens12to17 => 'jovenes',
    adults => 'adultos',
  };

  static AgeGroup fromDb(String value) => AgeGroup.values.firstWhere(
    (g) => g.dbValue == value,
    orElse: () => adults,
  );
}
