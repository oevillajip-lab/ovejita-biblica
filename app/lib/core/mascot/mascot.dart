/// Mascota del jugador (tabla `mascots`). Por defecto, la ovejita.
class Mascot {
  const Mascot({
    required this.userId,
    required this.characterId,
    required this.name,
    required this.skinTone,
    this.equippedAccessories = const {},
    this.hunger = 0,
  });

  final String userId;
  final String characterId;
  final String name;

  /// Id del tono de piel, definido en el character.json del personaje.
  final String skinTone;

  /// Accesorio puesto en cada espacio: { "head": "gorro_lana", ... }.
  final Map<String, String> equippedAccessories;

  /// 0 = satisfecha, 100 = con mucha hambre. Solo lo cambia el servidor.
  final int hunger;

  factory Mascot.fromRow(Map<String, dynamic> row) {
    return Mascot(
      userId: row['user_id'] as String,
      characterId: row['character_id'] as String,
      name: row['name'] as String,
      skinTone: row['skin_tone'] as String,
      equippedAccessories:
          (row['equipped_accessories'] as Map<String, dynamic>? ?? const {})
              .map((k, v) => MapEntry(k, v as String)),
      hunger: row['hunger'] as int? ?? 0,
    );
  }

  /// Campos que la app puede crear. `hunger` y `last_fed_at` los maneja el servidor.
  Map<String, dynamic> toInsertRow() => {
        'user_id': userId,
        'character_id': characterId,
        'name': name,
        'skin_tone': skinTone,
        'equipped_accessories': equippedAccessories,
      };
}
