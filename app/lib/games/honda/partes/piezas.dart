// Honda: ladrillos, pedazos que vuelan y acciones de Goliat.
part of '../honda_game.dart';

class _Brick {
  _Brick(
    this.rect,
    this.mat,
    this.hits, {
    this.heart = false,
    this.lampara = false,
  }) : maxHits = hits;

  /// Se mueve si se suelta con el pisotón de Goliat.
  Rect rect;
  final String mat;

  /// Pisotón: titila un instante antes de caer.
  double titila = 0;

  /// Velocidad al caer (null: sigue en la muralla).
  double? cae;
  bool get suelto => titila > 0 || cae != null;

  /// Dureza (sube con el nivel) y lo que le queda.
  final double maxHits;
  double hits;

  /// Esconde un corazón o una lamparita: se ven encima del bloque, con su
  /// forma real (sin estirarse al ancho del ladrillo).
  final bool heart;
  final bool lampara;

  String get image {
    if (mat == 'bronce') return 'bloque-bronce-agrietado';
    return hits < maxHits ? 'bloque-$mat-agrietado' : 'bloque-$mat-entero';
  }
}

/// Pedacito que vuela y se desvanece (escombro, polvo, premio que cae).
class _Bit {
  _Bit(
    this.img,
    this.pos,
    this.vel,
    this.size, {
    this.spin = 0,
    this.life = 1.2,
    this.gravity = 900,
    this.grow = 0,
    this.prize,
  });
  final String img;
  Offset pos, vel;
  double size, spin, angle = 0, life, age = 0;
  final double gravity, grow;

  /// 'espiga', 'corazon' o 'lampara' si se puede atrapar.
  final String? prize;

  /// Pedazo de roca que todavía puede lastimar (los dos pedazos de una
  /// misma roca lastiman una sola vez).
  bool hiere = false;
  int grupo = 0;
}

enum _GAction { walk, throwRock, shield, jump, fall }
