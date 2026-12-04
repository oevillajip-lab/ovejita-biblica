/// Nombres de la economía del juego. Vienen de `app_config.economy`, así que
/// se pueden cambiar desde el servidor sin publicar otra versión.
///
/// - Pasos: experiencia. Solo suben y marcan el nivel.
/// - Espigas: alimento de la ovejita.
/// - Talentos: monedas que se gastan (mapa, tienda...).
class EconomyNames {
  const EconomyNames({
    required this.steps,
    required this.stepsLong,
    required this.food,
    required this.coins,
    required this.levels,
  });

  final String steps;
  final String stepsLong;
  final String food;
  final String coins;

  /// Nombre de cada nivel, de menos a más.
  final List<String> levels;

  static const defaults = EconomyNames(
    steps: 'Pasos',
    stepsLong: 'Pasos del Peregrino',
    food: 'Espigas',
    coins: 'Talentos',
    levels: [
      'Semillita',
      'Oyente',
      'Caminante',
      'Aprendiz',
      'Explorador',
      'Sembrador',
      'Pescador',
      'Mensajero',
      'Discípulo',
      'Siervo fiel',
      'Siervo fiel de oro',
    ],
  );

  /// Nombre del nivel. Pasado el último, se agregan estrellas:
  /// "Pastor ★", "Pastor ★★"...
  String levelName(int level) {
    if (levels.isEmpty) return 'Nivel $level';
    if (level <= levels.length) return levels[level - 1 < 0 ? 0 : level - 1];
    final extra = level - levels.length;
    return extra <= 5
        ? '${levels.last} ${'★' * extra}'
        : '${levels.last} ★$extra';
  }

  factory EconomyNames.fromJson(Map<String, dynamic> json) => EconomyNames(
    steps: json['steps'] as String? ?? defaults.steps,
    stepsLong: json['steps_long'] as String? ?? defaults.stepsLong,
    food: json['food'] as String? ?? defaults.food,
    coins: json['coins'] as String? ?? defaults.coins,
    levels:
        (json['levels'] as List?)?.whereType<String>().toList() ??
        defaults.levels,
  );
}
