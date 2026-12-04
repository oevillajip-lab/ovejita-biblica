import 'dart:math' as math;

/// Niveles según los Pasos. Misma fórmula que `level_for_steps` en el
/// servidor: el nivel L empieza en [base] * L * (L - 1) Pasos, con [base]
/// de app_config (economia.niveles.base).
class PlayerLevel {
  const PlayerLevel(this.steps);

  /// Pasos acumulados (experiencia).
  final int steps;

  /// Pasos del nivel 2 (economia.niveles.base). La pone la app al leer la
  /// configuración.
  static int base = 100;

  /// Pasos de cada nivel (economy.niveles con «pasos»); null: la fórmula.
  /// Pasado el último, cada nivel más pide el último salto (igual que el
  /// servidor).
  static List<int>? pasosPorNivel;

  static int startOf(int level) {
    final l = pasosPorNivel;
    if (l != null && l.isNotEmpty) {
      if (level <= 1) return 0;
      if (level <= l.length) return l[level - 1];
      final salto = math.max(l.last - (l.length > 1 ? l[l.length - 2] : 0), 1);
      return l.last + (level - l.length) * salto;
    }
    return base * level * (level - 1);
  }

  int get level {
    final s = math.max(steps, 0);
    final l = pasosPorNivel;
    if (l != null && l.isNotEmpty) {
      if (s < l.last) return math.max(1, l.where((p) => p <= s).length);
      final salto = math.max(l.last - (l.length > 1 ? l[l.length - 2] : 0), 1);
      return l.length + (s - l.last) ~/ salto;
    }
    return math.max(
      1,
      ((1 + math.sqrt(1 + 4.0 * s / math.max(base, 1))) / 2).floor(),
    );
  }

  /// Pasos que faltan para el próximo nivel.
  int get toNext => startOf(level + 1) - steps;

  /// Avance dentro del nivel actual, de 0 a 1.
  double get progress {
    final from = startOf(level);
    final to = startOf(level + 1);
    return ((steps - from) / (to - from)).clamp(0.0, 1.0);
  }
}
