import 'dart:math' as math;

/// Niveles según los Pasos. Misma fórmula que `level_for_steps` en el
/// servidor: el nivel L empieza en 100 * L * (L - 1) Pasos.
class PlayerLevel {
  const PlayerLevel(this.steps);

  /// Pasos acumulados (experiencia).
  final int steps;

  static int startOf(int level) => 100 * level * (level - 1);

  int get level =>
      math.max(1, ((1 + math.sqrt(1 + math.max(steps, 0) / 25.0)) / 2).floor());

  /// Pasos que faltan para el próximo nivel.
  int get toNext => startOf(level + 1) - steps;

  /// Avance dentro del nivel actual, de 0 a 1.
  double get progress {
    final from = startOf(level);
    final to = startOf(level + 1);
    return ((steps - from) / (to - from)).clamp(0.0, 1.0);
  }
}
