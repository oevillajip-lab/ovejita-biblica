/// Reglas del hambre (app_config 'hambre'; las mismas que usa el servidor):
/// cuánto sube por hora, desde cuándo tiene hambre, desde cuándo está triste
/// y cuántas espigas cuesta una comida.
class HungerRules {
  const HungerRules({
    this.perHour = 5,
    this.hungryFrom = 60,
    this.sadFrom = 80,
    this.mealCost = 3,
    this.bienAlimentada = 40,
    this.premioPct = 20,
  });

  factory HungerRules.fromJson(Map<String, dynamic> j) => HungerRules(
    perHour: (j['por_hora'] as num?)?.toDouble() ?? 5,
    hungryFrom: (j['con_hambre'] as num?)?.toInt() ?? 60,
    sadFrom: (j['triste'] as num?)?.toInt() ?? 80,
    mealCost: (j['comida_espigas'] as num?)?.toInt() ?? 3,
    bienAlimentada: (j['bien_alimentada'] as num?)?.toInt() ?? 40,
    premioPct: (j['premio_pct'] as num?)?.toInt() ?? 20,
  );

  final double perHour;
  final int hungryFrom;
  final int sadFrom;
  final int mealCost;

  /// Con el hambre hasta acá está bien alimentada: cada premio de avance
  /// suma [premioPct] por ciento más (lo aplica el servidor).
  final int bienAlimentada;
  final int premioPct;

  static const defaults = HungerRules();
}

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

  /// Hambre de ahora: la panza se vacía sola con el tiempo (misma regla
  /// que el servidor).
  int hungerAt(DateTime now, [HungerRules rules = HungerRules.defaults]) {
    final since = lastFedAt ?? createdAt;
    if (since == null) return hunger;
    final hours = now.difference(since).inSeconds / 3600;
    return (hunger + (hours * rules.perHour).floor()).clamp(0, 100);
  }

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
