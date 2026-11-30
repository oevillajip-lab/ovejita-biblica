import 'dart:ui' show lerpDouble;

/// Cómo se mueve el esqueleto del personaje en un estado de ánimo. Todos los
/// valores son números para poder pasar de una emoción a otra de a poco
/// (sin saltos bruscos).
class PuppetPose {
  const PuppetPose({
    this.breathHz = 0.38,
    this.breathDepth = 0.012,
    this.bounce = 0,
    this.bounceHz = 1.1,
    this.headTilt = 0,
    this.headDrop = 0,
    this.headSway = 0.035,
    this.swayHz = 0.21,
    this.headShake = 0,
    this.bodyLean = 0,
    this.crouch = 0,
    this.tremble = 0,
    this.earsDroop = 0.05,
    this.armsUp = 0,
    this.armRightUp = 0,
    this.wave = 0,
    this.earFlicks = 1,
  });

  /// Respiraciones por segundo y cuánto se infla la lana (fracción).
  final double breathHz;
  final double breathDepth;

  /// Altura del salto (unidades del lienzo) y saltos por segundo.
  final double bounce;
  final double bounceHz;

  /// Inclinación fija de la cabeza (radianes, + hacia la derecha).
  final double headTilt;

  /// Cuánto baja la cabeza (unidades del lienzo; negativo = la levanta).
  final double headDrop;

  /// Vaivén suave de la cabeza (radianes) y su ritmo.
  final double headSway;
  final double swayHz;

  /// Negar con la cabeza (radianes).
  final double headShake;

  /// Inclinación del cuerpo (radianes).
  final double bodyLean;

  /// Se encoge (0 a 1).
  final double crouch;

  /// Temblor (unidades del lienzo).
  final double tremble;

  /// Orejas: 1 caídas, 0 normales, negativo paradas.
  final double earsDroop;

  /// Brazos: 1 arriba, 0 abajo, negativo pegados al cuerpo.
  final double armsUp;

  /// Extra para el brazo derecho (por ejemplo, la mano en el mentón).
  final double armRightUp;

  /// Saludo con el brazo derecho (0 a 1).
  final double wave;

  /// Movimientos sueltos de oreja de vez en cuando (0 a 1).
  final double earFlicks;

  static PuppetPose lerp(PuppetPose a, PuppetPose b, double t) {
    double l(double x, double y) => lerpDouble(x, y, t)!;
    return PuppetPose(
      breathHz: l(a.breathHz, b.breathHz),
      breathDepth: l(a.breathDepth, b.breathDepth),
      bounce: l(a.bounce, b.bounce),
      bounceHz: l(a.bounceHz, b.bounceHz),
      headTilt: l(a.headTilt, b.headTilt),
      headDrop: l(a.headDrop, b.headDrop),
      headSway: l(a.headSway, b.headSway),
      swayHz: l(a.swayHz, b.swayHz),
      headShake: l(a.headShake, b.headShake),
      bodyLean: l(a.bodyLean, b.bodyLean),
      crouch: l(a.crouch, b.crouch),
      tremble: l(a.tremble, b.tremble),
      earsDroop: l(a.earsDroop, b.earsDroop),
      armsUp: l(a.armsUp, b.armsUp),
      armRightUp: l(a.armRightUp, b.armRightUp),
      wave: l(a.wave, b.wave),
      earFlicks: l(a.earFlicks, b.earFlicks),
    );
  }
}
