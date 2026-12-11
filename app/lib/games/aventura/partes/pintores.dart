// Aventura: lo que dibuja el juego mismo (sin imágenes): cielo con su sol o
// luna, el suelo de frente, el agua, las plataformas, el fuego, la
// tiniebla y el viento.
part of '../aventura_game.dart';

/// Cielo de un color a otro, estrellas de noche y el sol o la luna, que van
/// siempre con la ovejita (no son parte del fondo).
class _CieloPintor extends CustomPainter {
  _CieloPintor(this.cielo, this.t);

  final _Cielo cielo;
  final double t;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [cielo.arriba, cielo.abajo],
        ).createShader(r),
    );
    if (cielo.estrellas) {
      final rnd = math.Random(3);
      for (var i = 0; i < 36; i++) {
        final p = Offset(
          rnd.nextDouble() * s.width,
          rnd.nextDouble() * s.height * 0.5,
        );
        final brillo = 0.4 + 0.6 * (0.5 + 0.5 * math.sin(t * 2 + i));
        canvas.drawCircle(
          p,
          1 + rnd.nextDouble() * 1.6,
          Paint()..color = Colors.white.withValues(alpha: brillo),
        );
      }
    }
    final c = Offset(s.width * 0.82, s.height * 0.15);
    final radio = s.height * 0.065;
    switch (cielo.astro) {
      case 'sol':
        pintarSol(canvas, c, radio, t);
      case 'luna':
        pintarLuna(canvas, c, radio);
    }
  }

  @override
  bool shouldRepaint(_CieloPintor old) => true;
}

/// El suelo de frente (como en Mario): tierra con su textura y el borde de
/// arriba de otro color; el agua de los pozos y las plataformas.
class _SueloPintor extends CustomPainter {
  _SueloPintor({
    required this.tramos,
    required this.agua,
    required this.plats,
    required this.suelo,
    required this.cam,
    required this.t,
  });

  final List<_Tramo> tramos;
  final List<(double, double)> agua;
  final List<_Plat> plats;
  final _Suelo suelo;

  final double cam, t;

  @override
  void paint(Canvas canvas, Size s) {
    final h = s.height;
    double sx(double x) => (x - cam) * h;
    final ancho = s.width;

    // Pozos: un hueco oscuro (se nota que ahí no hay piso). Los de agua
    // llevan agua encima.
    for (var i = 1; i < tramos.length; i++) {
      final a = tramos[i - 1], b = tramos[i];
      if (sx(b.desde) < 0 || sx(a.hasta) > ancho) continue;
      final arriba =
          math.min(a.puntos.last.dy, b.puntos.first.dy) * h + h * 0.03;
      final r = Rect.fromLTRB(sx(a.hasta), arriba, sx(b.desde), h);
      canvas.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(suelo.tierra, Colors.black, 0.45)!,
              Color.lerp(suelo.borde, Colors.black, 0.75)!,
            ],
          ).createShader(r),
      );
    }

    // Agua (en los pozos con agua).
    for (final (a, b) in agua) {
      if (sx(b) < 0 || sx(a) > ancho) continue;
      final arriba = 0.9 * h;
      final ola = Path()..moveTo(sx(a), h);
      for (var x = sx(a); x <= sx(b); x += 6) {
        ola.lineTo(x, arriba + math.sin(x * 0.05 + t * 3) * h * 0.008);
      }
      ola
        ..lineTo(sx(b), h)
        ..close();
      canvas.drawPath(ola, Paint()..color = const Color(0xFF3B8FD9));
      canvas.drawPath(
        ola,
        Paint()
          ..color = const Color(0xFF9FD4FF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = h * 0.006,
      );
    }

    for (final tr in tramos) {
      if (sx(tr.hasta) < -10 || sx(tr.desde) > ancho + 10) continue;
      final p = Path()..moveTo(sx(tr.desde), h + 2);
      for (final pt in tr.puntos) {
        p.lineTo(sx(pt.dx), pt.dy * h);
      }
      p
        ..lineTo(sx(tr.hasta), h + 2)
        ..close();
      canvas.drawPath(p, Paint()..color = suelo.tierra);
      canvas.save();
      canvas.clipPath(p);
      _textura(canvas, tr, h, sx, s);
      canvas.restore();
      // El borde de arriba (pasto, arena...) siguiendo el perfil.
      final borde = Path()
        ..moveTo(sx(tr.puntos.first.dx), tr.puntos.first.dy * h);
      for (final pt in tr.puntos.skip(1)) {
        borde.lineTo(sx(pt.dx), pt.dy * h);
      }
      canvas.drawPath(
        borde.shift(Offset(0, h * 0.018)),
        Paint()
          ..color = suelo.arriba
          ..style = PaintingStyle.stroke
          ..strokeWidth = h * 0.04
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        borde,
        Paint()
          ..color = suelo.borde
          ..style = PaintingStyle.stroke
          ..strokeWidth = h * 0.007
          ..strokeJoin = StrokeJoin.round,
      );
      // Lados del pozo.
      final lado = Paint()
        ..color = suelo.borde
        ..strokeWidth = h * 0.007;
      canvas.drawLine(
        Offset(sx(tr.desde), tr.puntos.first.dy * h),
        Offset(sx(tr.desde), h),
        lado,
      );
      canvas.drawLine(
        Offset(sx(tr.hasta), tr.puntos.last.dy * h),
        Offset(sx(tr.hasta), h),
        lado,
      );
    }

    // Plataformas: un bloque del mismo suelo.
    for (final pl in plats) {
      if (sx(pl.x + pl.w) < 0 || sx(pl.x) > ancho) continue;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(sx(pl.x), pl.y * h, pl.w * h, h * 0.055),
        Radius.circular(h * 0.012),
      );
      canvas.drawRRect(r, Paint()..color = suelo.tierra);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(sx(pl.x), pl.y * h, pl.w * h, h * 0.018),
          topLeft: Radius.circular(h * 0.012),
          topRight: Radius.circular(h * 0.012),
        ),
        Paint()..color = suelo.arriba,
      );
      canvas.drawRRect(
        r,
        Paint()
          ..color = suelo.borde
          ..style = PaintingStyle.stroke
          ..strokeWidth = h * 0.006,
      );
    }
  }

  /// Puntos, grietas o ladrillos, fijos al mundo (no bailan al moverse).
  void _textura(
    Canvas canvas,
    _Tramo tr,
    double h,
    double Function(double) sx,
    Size s,
  ) {
    final pincel = Paint()
      ..color = suelo.detalle
      ..strokeWidth = h * 0.005
      ..strokeCap = StrokeCap.round;
    final paso = 0.09;
    final desde = math.max(tr.desde, cam - 0.2);
    final hasta = math.min(tr.hasta, cam + s.width / h + 0.2);
    var i = (desde / paso).floor();
    for (var x = i * paso; x < hasta; x += paso, i++) {
      for (var fila = 0; fila < 4; fila++) {
        final y = 0.6 + fila * 0.09 + ((i * 7 + fila * 3) % 5) * 0.012;
        final px = sx(x + ((i * 13 + fila * 5) % 7) * 0.008);
        switch (suelo.dibujo) {
          case 'ladrillos':
            final desfase = fila.isOdd ? paso / 2 : 0.0;
            canvas.drawLine(
              Offset(sx(x + desfase), (0.6 + fila * 0.09) * h),
              Offset(sx(x + desfase), (0.69 + fila * 0.09) * h),
              pincel,
            );
            canvas.drawLine(
              Offset(sx(x), (0.6 + fila * 0.09) * h),
              Offset(sx(x + paso), (0.6 + fila * 0.09) * h),
              pincel,
            );
          case 'grietas':
            if ((i + fila) % 3 == 0) {
              canvas.drawLine(
                Offset(px, y * h),
                Offset(px + h * 0.02, (y + 0.025) * h),
                pincel,
              );
            }
          default:
            canvas.drawCircle(Offset(px, y * h), h * 0.006, pincel);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_SueloPintor old) => true;
}

/// Fuego blandito que se estira y se encoge (tres llamas superpuestas).
class _FuegoPintor extends CustomPainter {
  _FuegoPintor(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size s) {
    void llama(double k, Color c, double fase) {
      final w = s.width * k,
          alto = s.height * k * (1 + 0.08 * math.sin(t * 9 + fase));
      final base = Offset(s.width / 2, s.height);
      final punta = base + Offset(math.sin(t * 6 + fase) * w * 0.12, -alto);
      final p = Path()
        ..moveTo(base.dx - w / 2, base.dy)
        ..quadraticBezierTo(
          base.dx - w * 0.6,
          base.dy - alto * 0.55,
          punta.dx,
          punta.dy,
        )
        ..quadraticBezierTo(
          base.dx + w * 0.6,
          base.dy - alto * 0.55,
          base.dx + w / 2,
          base.dy,
        )
        ..close();
      canvas.drawPath(p, Paint()..color = c);
    }

    llama(1, const Color(0xFFE53935), 0);
    llama(0.72, const Color(0xFFFF9800), 1.3);
    llama(0.45, const Color(0xFFFFEB3B), 2.1);
    canvas.drawPath(
      Path()..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            s.width * 0.1,
            s.height * 0.9,
            s.width * 0.8,
            s.height * 0.1,
          ),
          const Radius.circular(4),
        ),
      ),
      Paint()..color = const Color(0xFF6D4C41),
    );
  }

  @override
  bool shouldRepaint(_FuegoPintor old) => true;
}

/// La tiniebla: una nube oscura y blandita con ojitos (asusta poco).
class _TinieblaPintor extends CustomPainter {
  _TinieblaPintor(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height / 2);
    final p = Path();
    const lados = 14;
    for (var i = 0; i <= lados; i++) {
      final a = i * 2 * math.pi / lados;
      final r = 1 + 0.12 * math.sin(a * 3 + t * 4);
      final pt =
          c +
          Offset(
            math.cos(a) * s.width * 0.48 * r,
            math.sin(a) * s.height * 0.44 * r,
          );
      if (i == 0) {
        p.moveTo(pt.dx, pt.dy);
      } else {
        p.lineTo(pt.dx, pt.dy);
      }
    }
    p.close();
    canvas.drawPath(p, Paint()..color = const Color(0xE6261B3A));
    final ojo = Paint()..color = Colors.white;
    final pupila = Paint()..color = const Color(0xFF261B3A);
    for (final dx in [-0.16, 0.16]) {
      final o = c + Offset(s.width * dx, -s.height * 0.06);
      canvas.drawCircle(o, s.width * 0.09, ojo);
      canvas.drawCircle(
        o + Offset(-s.width * 0.03, 0),
        s.width * 0.045,
        pupila,
      );
    }
  }

  @override
  bool shouldRepaint(_TinieblaPintor old) => true;
}

/// Viento: rayas que corren hacia atrás (empuja a la ovejita).
class _VientoPintor extends CustomPainter {
  _VientoPintor(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size s) {
    final pincel = Paint()
      ..color = Colors.white.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.height * 0.035
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 5; i++) {
      final y = s.height * (0.15 + i * 0.17);
      final x = s.width * (1 - ((t * 0.9 + i * 0.37) % 1.2));
      final p = Path()
        ..moveTo(x, y)
        ..lineTo(x + s.width * 0.3, y)
        ..arcToPoint(
          Offset(x + s.width * 0.3, y - s.height * 0.12),
          radius: Radius.circular(s.height * 0.06),
          clockwise: false,
        );
      canvas.drawPath(p, pincel);
    }
  }

  @override
  bool shouldRepaint(_VientoPintor old) => true;
}
