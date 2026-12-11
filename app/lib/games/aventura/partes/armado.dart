// Aventura: el camino de cada nivel, armado siempre igual (semilla fija por
// nivel) con los «ingredientes» de su mundo.
part of '../aventura_game.dart';

/// Un tramo de suelo continuo (entre pozos): su perfil, de izquierda a
/// derecha. Las subidas y bajadas son rampas; los escalones, rampas muy
/// paradas (hay que saltarlas).
class _Tramo {
  _Tramo(this.puntos);

  final List<Offset> puntos;

  double get desde => puntos.first.dx;
  double get hasta => puntos.last.dx;

  /// Altura del piso en [x] (null si [x] cae fuera del tramo).
  double? alturaEn(double x) {
    if (x < desde || x > hasta) return null;
    for (var i = 1; i < puntos.length; i++) {
      final a = puntos[i - 1], b = puntos[i];
      if (x <= b.dx) {
        final t = b.dx == a.dx ? 1.0 : (x - a.dx) / (b.dx - a.dx);
        return a.dy + (b.dy - a.dy) * t;
      }
    }
    return puntos.last.dy;
  }
}

/// Plataforma en el aire: se pisa desde arriba.
class _Plat {
  _Plat(
    this.x,
    this.y,
    this.w, {
    this.dx = 0,
    this.dy = 0,
    this.vel = 0,
    this.fase = 0,
  }) : x0 = x,
       y0 = y;

  double x, y;
  final double w;

  /// Plataforma que se mueve: va y viene [dx] (de lado) o [dy] (arriba y
  /// abajo) alrededor de donde empezó, a [vel] vueltas por segundo.
  final double x0, y0, dx, dy, vel, fase;

  /// La mueve al instante [t]; devuelve cuánto se corrió (para llevar a la
  /// ovejita si está parada encima).
  (double, double) mover(double t) {
    if (vel == 0) return (0, 0);
    final s = math.sin(t * vel * 2 * math.pi + fase);
    final nx = x0 + dx * s, ny = y0 + dy * s;
    final corrio = (nx - x, ny - y);
    x = nx;
    y = ny;
    return corrio;
  }
}

/// Algo del camino: peligro, animal, premio, bandera o meta.
class _Cosa {
  _Cosa(this.id, this.obj, this.x, this.y) : origen = x;

  final String id;
  final _Objeto obj;
  double x;

  /// Base del dibujo (donde se apoya).
  double y;
  final double origen;

  /// Para los que caminan o ruedan.
  double dir = -1;
  double vy = 0;

  /// La que cae: ya empezó a caer.
  bool cayendo = false;

  /// Ya se juntó o desapareció.
  bool fuera = false;

  /// Fase de la animación (cada uno distinto).
  double fase = 0;
}

extension _AventuraArmado on _AventuraGameState {
  /// Arma el nivel: suelo con subidas, bajadas, escalones, pozos y agua;
  /// plataformas, peligros, animales, premios, la bandera y la meta.
  void _armar() {
    final n = _nivel;
    final rnd = math.Random(n.id.hashCode ^ (_vuelta * 7919));
    final dif = (n.dificultad + _vuelta * 0.15).clamp(0.0, 1.2);
    // Más peligros, pozos y agua cuanto más difícil.
    final piezas = {
      for (final e in n.piezas.entries)
        e.key: const {'obstaculo', 'zanja', 'agua', 'escalones'}.contains(e.key)
            ? e.value * (1 + dif)
            : e.value,
    };
    // Un mazo con las piezas según su peso, mezclado: salen todas antes de
    // repetir (variado, sin rachas de lo mismo).
    final mazo = <String>[];
    String elegir() {
      if (mazo.isEmpty) {
        for (final e in piezas.entries) {
          for (var i = 0; i < e.value.round(); i++) {
            mazo.add(e.key);
          }
        }
        if (mazo.isEmpty) mazo.add('llano');
        mazo.shuffle(rnd);
      }
      return mazo.removeLast();
    }

    String premioAlAzar() {
      final p = n.premios;
      final t = p.values.fold<double>(0, (a, b) => a + b);
      var r = rnd.nextDouble() * t;
      for (final e in p.entries) {
        r -= e.value;
        if (r <= 0) return e.key;
      }
      return 'espiga';
    }

    _tramos.clear();
    _plats.clear();
    _cosas.clear();
    _agua.clear();
    var y = 0.8;
    var x = -2.0;
    var pts = <Offset>[Offset(x, y)];
    x = 2.2;
    pts.add(Offset(x, y));

    void poner(String id, double cx, double base) {
      final o = _datos.objetos[id];
      if (o == null) return;
      _cosas.add(_Cosa(id, o, cx, base - o.vuela)..fase = rnd.nextDouble() * 6);
    }

    void cortar(double hueco, {bool agua = false}) {
      _tramos.add(_Tramo(pts));
      if (agua) _agua.add((x, x + hueco));
      x += hueco;
      pts = [Offset(x, y)];
    }

    var banderaPuesta = false;
    while (x < n.largo) {
      if (!banderaPuesta && x > n.largo * 0.5) {
        banderaPuesta = true;
        _banderaX = x + 0.5;
        poner('bandera', _banderaX, y);
        x += 1.2;
        pts.add(Offset(x, y));
        continue;
      }
      switch (elegir()) {
        case 'subida':
          final dy = 0.05 + rnd.nextDouble() * 0.09;
          final ny = math.max(0.56, y - dy);
          x += 0.8 + rnd.nextDouble() * 0.6;
          y = ny;
          pts.add(Offset(x, y));
          x += 0.5;
          pts.add(Offset(x, y));
        case 'bajada':
          final dy = 0.05 + rnd.nextDouble() * 0.09;
          final ny = math.min(0.86, y + dy);
          x += 0.8 + rnd.nextDouble() * 0.6;
          y = ny;
          pts.add(Offset(x, y));
          x += 0.5;
          pts.add(Offset(x, y));
        case 'escalones':
          final sube = y > 0.68 || rnd.nextBool();
          for (var i = 0; i < 3; i++) {
            final ny = (sube ? y - 0.055 : y + 0.055).clamp(0.56, 0.86);
            x += 0.02;
            y = ny;
            pts.add(Offset(x, y));
            x += 0.38;
            pts.add(Offset(x, y));
          }
        case 'zanja':
          x += 0.4;
          pts.add(Offset(x, y));
          cortar(0.28 + rnd.nextDouble() * (0.18 + 0.3 * dif));
          x += 0.4;
          pts.add(Offset(x, y));
        case 'agua':
          x += 0.4;
          pts.add(Offset(x, y));
          final ancho = 0.55 + rnd.nextDouble() * (0.3 + 0.4 * dif);
          final antes = x;
          cortar(ancho, agua: true);
          // Agua ancha: una plataforma en el medio.
          if (ancho > 0.7) {
            _plats.add(_Plat(antes + ancho / 2 - 0.17, y - 0.1, 0.34));
          }
          x += 0.4;
          pts.add(Offset(x, y));
        case 'plataformas':
          x += 0.4;
          pts.add(Offset(x, y));
          final cuantas = 2 + rnd.nextInt(2);
          final hueco = 0.5 + cuantas * 0.45;
          final antes = x;
          cortar(hueco, agua: rnd.nextDouble() < 0.4);
          for (var i = 0; i < cuantas; i++) {
            final px =
                antes +
                0.2 +
                i * (hueco - 0.4) / math.max(1, cuantas - 1) -
                0.16;
            final py = y - 0.1 - (i.isOdd ? 0.08 : 0);
            _plats.add(_Plat(px, py, 0.32));
            poner(premioAlAzar(), px + 0.16, py - 0.04);
          }
          x += 0.4;
          pts.add(Offset(x, y));
        case 'moviles':
          // Pozo con plataformas que se mueven: hay que esperar el momento.
          x += 0.4;
          pts.add(Offset(x, y));
          final ancho = 1.3 + rnd.nextDouble() * (0.3 + 0.4 * dif);
          final antes = x;
          cortar(ancho, agua: rnd.nextDouble() < 0.5);
          final vel = _datos.f('moviles_velocidad', 0.25) * (1 + 0.6 * dif);
          if (rnd.nextBool()) {
            // Una que va y viene de lado a lado del pozo.
            _plats.add(
              _Plat(
                antes + ancho / 2 - 0.15,
                y - 0.06,
                0.3,
                dx: ancho / 2 - 0.25,
                vel: vel,
              ),
            );
            poner(premioAlAzar(), antes + ancho / 2, y - 0.1);
          } else {
            // Dos que suben y bajan, a destiempo.
            for (var i = 0; i < 2; i++) {
              _plats.add(
                _Plat(
                  antes + ancho * (i == 0 ? 0.3 : 0.7) - 0.14,
                  y - 0.08,
                  0.28,
                  dy: 0.1,
                  vel: vel,
                  fase: i * math.pi,
                ),
              );
            }
          }
          x += 0.4;
          pts.add(Offset(x, y));
        case 'obstaculo':
          if (n.obstaculos.isEmpty) continue;
          final id = n.obstaculos[rnd.nextInt(n.obstaculos.length)];
          final o = _datos.objetos[id];
          x += 0.7;
          pts.add(Offset(x, y));
          if (o != null && o.cae) {
            // Cae desde arriba al acercarse.
            poner(id, x, y - 0.75);
          } else {
            poner(id, x, y);
          }
          x += o != null && o.empuja > 0 ? 1.1 : 0.7;
          pts.add(Offset(x, y));
        case 'animal':
          if (n.animales.isEmpty) continue;
          final id = n.animales[rnd.nextInt(n.animales.length)];
          x += 0.8;
          pts.add(Offset(x, y));
          poner(id, x, y);
          // Encima del animal, un premio para invitar a saltar.
          poner(premioAlAzar(), x, y - 0.4);
          x += 0.8;
          pts.add(Offset(x, y));
        case 'premios':
          final cuantos = 3 + rnd.nextInt(3);
          for (var i = 0; i < cuantos; i++) {
            final arco = math.sin(math.pi * i / math.max(1, cuantos - 1));
            poner(premioAlAzar(), x + 0.3 + i * 0.16, y - 0.06 - arco * 0.12);
          }
          x += 0.4 + cuantos * 0.16;
          pts.add(Offset(x, y));
        default: // llano
          x += 0.6 + rnd.nextDouble() * 0.6;
          pts.add(Offset(x, y));
      }
    }
    // Llegada: llano largo y la meta del mundo.
    x += 1.4;
    pts.add(Offset(x, y));
    _metaX = x;
    poner(n.meta, x + 0.2, y);
    x += 3;
    pts.add(Offset(x, y));
    _tramos.add(_Tramo(pts));
  }

  /// Altura del piso en [x] (null: pozo o agua).
  double? _piso(double x) {
    for (final t in _tramos) {
      final h = t.alturaEn(x);
      if (h != null) return h;
    }
    return null;
  }
}
