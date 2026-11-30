/// Mascota del jugador (tabla `mascots`): la ovejita o el ovejito
/// (`characterId`).
class Mascot {
  const Mascot({
    required this.userId,
    required this.characterId,
    required this.name,
    this.equippedAccessories = const {},
    this.hunger = 0,
    this.lastFedAt,
    this.createdAt,
  });

  final String userId;
  final String characterId;
  final String name;

  /// Accesorio puesto en cada espacio: { "head": "gorro_lana", ... }.
  final Map<String, String> equippedAccessories;

  /// Hambre guardada la última vez que comió: 0 = llena, 100 = con mucha
  /// hambre. Solo lo cambia el servidor.
  final int hunger;

  final DateTime? lastFedAt;
  final DateTime? createdAt;

  /// Cuánta hambre sube por hora (misma regla que el servidor).
  static const hungerPerHour = 4;

  /// A partir de este valor la ovejita se ve con hambre.
  static const hungryFrom = 60;

  /// Hambre de ahora: la panza se vacía sola con el tiempo.
  int hungerAt(DateTime now) {
    final since = lastFedAt ?? createdAt;
    if (since == null) return hunger;
    final hours = now.difference(since).inSeconds / 3600;
    return (hunger + (hours * hungerPerHour).floor()).clamp(0, 100);
  }

  int get hungerNow => hungerAt(DateTime.now());

  Mascot copyWith({int? hunger, DateTime? lastFedAt}) => Mascot(
    userId: userId,
    characterId: characterId,
    name: name,
    equippedAccessories: equippedAccessories,
    hunger: hunger ?? this.hunger,
    lastFedAt: lastFedAt ?? this.lastFedAt,
    createdAt: createdAt,
  );

  factory Mascot.fromRow(Map<String, dynamic> row) {
    return Mascot(
      userId: row['user_id'] as String,
      characterId: row['character_id'] as String,
      name: row['name'] as String,
      equippedAccessories:
          (row['equipped_accessories'] as Map<String, dynamic>? ?? const {})
              .map((k, v) => MapEntry(k, v as String)),
      hunger: (row['hunger'] as num?)?.toInt() ?? 0,
      lastFedAt: DateTime.tryParse(row['last_fed_at'] as String? ?? ''),
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? ''),
    );
  }

  /// Copia completa para guardar en el teléfono (jugar sin conexión).
  Map<String, dynamic> toCacheRow() => {
    'user_id': userId,
    'character_id': characterId,
    'name': name,
    'equipped_accessories': equippedAccessories,
    'hunger': hunger,
    'last_fed_at': lastFedAt?.toIso8601String(),
    'created_at': createdAt?.toIso8601String(),
  };

  /// Campos que la app puede crear. `hunger` y `last_fed_at` los maneja el servidor.
  Map<String, dynamic> toInsertRow() => {
    'user_id': userId,
    'character_id': characterId,
    'name': name,
    'equipped_accessories': equippedAccessories,
  };
}
