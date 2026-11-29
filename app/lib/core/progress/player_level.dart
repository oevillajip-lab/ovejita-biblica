import 'dart:math' as math;

/// Niveles según los puntos. Misma fórmula que `level_for_points` en el
/// servidor: el nivel L empieza en 50 * L * (L - 1) puntos.
class PlayerLevel {
  const PlayerLevel(this.points);

  final int points;

  static int startOf(int level) => 50 * level * (level - 1);

  int get level => math.max(
    1,
    ((1 + math.sqrt(1 + math.max(points, 0) / 12.5)) / 2).floor(),
  );

  /// Puntos que faltan para el próximo nivel.
  int get toNext => startOf(level + 1) - points;

  /// Avance dentro del nivel actual, de 0 a 1.
  double get progress {
    final from = startOf(level);
    final to = startOf(level + 1);
    return ((points - from) / (to - from)).clamp(0.0, 1.0);
  }
}
