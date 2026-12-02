// Viajera: plataformas y cosas del camino.
part of '../viajera_game.dart';

/// Todo se mide en "alturas del recuadro" (u).
class _Plat {
  _Plat(this.x, this.y, this.w, this.img);
  final double x, y, w;
  final String img; // '' = piso del escenario
}

class _Thing {
  _Thing(this.kind, this.x, this.y);
  final String
  kind; // tuna, espinas, zorro, caja, tinaja, canasta, datiles, talento
  double x, y;
  bool gone = false;
  double dead = -1;
  bool get breakable => kind == 'caja' || kind == 'tinaja' || kind == 'canasta';
  bool get pickup => kind == 'datiles' || kind == 'talento';

  /// Lastima a la ovejita (se avisa con «¡!» antes de llegar).
  bool get peligro =>
      !gone &&
      (kind == 'tuna' || kind == 'espinas' || (kind == 'zorro' && dead < 0));
}

const _ground = 0.8;

/// Color desde '#RRGGBB' (archivo de juegos).
Color _hex(String? v, Color normal) {
  if (v == null || v.length != 7 || !v.startsWith('#')) return normal;
  final n = int.tryParse(v.substring(1), radix: 16);
  return n == null ? normal : Color(0xFF000000 | n);
}
