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
    this.niveles = const [],
  });

  /// Lo de cada nivel (economy.niveles): nombre, sello, texto y Pasos.
  final List<NivelInfo> niveles;

  /// Lo del nivel [level] (1, 2…); pasado el último, el último.
  NivelInfo? nivel(int level) => niveles.isEmpty
      ? null
      : niveles[(level - 1).clamp(0, niveles.length - 1)];

  /// Pasos de cada nivel si el servidor los puso en todos (si no, null: se
  /// usa la fórmula).
  List<int>? get pasosPorNivel {
    if (niveles.isEmpty || niveles.any((n) => n.pasos == null)) return null;
    return [for (final n in niveles) n.pasos!];
  }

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
    final nombres = niveles.isNotEmpty
        ? [for (final n in niveles) n.nombre]
        : levels;
    return _nombre(nombres, level);
  }

  static String _nombre(List<String> levels, int level) {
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
    niveles: [
      for (final n in (json['niveles'] as List?) ?? const [])
        if (n is Map && n['nombre'] is String)
          NivelInfo.desdeJson(Map<String, dynamic>.from(n)),
    ],
  );
}

/// Un nivel por Pasos: su nombre, su sello (moneda), qué significa y, si el
/// servidor lo dice, los Pasos para llegar.
class NivelInfo {
  const NivelInfo({
    required this.nombre,
    this.sello,
    this.texto = '',
    this.pasos,
  });

  final String nombre;
  final String? sello;
  final String texto;
  final int? pasos;

  factory NivelInfo.desdeJson(Map<String, dynamic> j) => NivelInfo(
    nombre: j['nombre'] as String,
    sello: j['sello'] is String && (j['sello'] as String).isNotEmpty
        ? j['sello'] as String
        : null,
    texto: (j['texto'] as String?) ?? '',
    pasos: (j['pasos'] as num?)?.toInt(),
  );
}
