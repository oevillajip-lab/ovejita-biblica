/// Rangos de edad. Definen el contenido, los juegos y el estilo de la app.
/// Los valores coinciden con el tipo `age_group` de la base de datos.
enum AgeGroup {
  kids3to6('kids_3_6', 'De 3 a 6 años'),
  kids7to11('kids_7_11', 'De 7 a 11 años'),
  teens12to17('teens_12_17', 'De 12 a 17 años'),
  adults('adults', 'Adulto');

  const AgeGroup(this.dbValue, this.label);

  /// Valor guardado en Supabase.
  final String dbValue;

  /// Texto para mostrar al usuario.
  final String label;

  /// Los perfiles de niños usan la tipografía y los botones infantiles.
  bool get isKid => this == kids3to6 || this == kids7to11;

  static AgeGroup fromDb(String value) => AgeGroup.values.firstWhere(
    (g) => g.dbValue == value,
    orElse: () => adults,
  );
}
