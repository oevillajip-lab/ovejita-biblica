import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_style.dart';

const _contorno = PlayfulColors.outline;

/// El sol sonriente (gira despacito y late): el del fondo de la app y el
/// que acompaña a la ovejita en la aventura.
void pintarSol(Canvas canvas, Offset c, double r, double t) {
  final rays = Paint()
    ..color = const Color(0xFFFFD54A)
    ..strokeWidth = r * 0.16
    ..strokeCap = StrokeCap.round;
  final turn = t * 0.15;
  final pulse = 1 + 0.06 * math.sin(t * 2);
  for (var i = 0; i < 12; i++) {
    final a = turn + i * math.pi / 6;
    final dir = Offset(math.cos(a), math.sin(a));
    canvas.drawLine(c + dir * r * 1.3, c + dir * r * 1.75 * pulse, rays);
  }
  canvas.drawCircle(c, r, Paint()..color = const Color(0xFFFFC93C));
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.12
      ..color = _contorno,
  );
  // Cara simpática.
  final eye = Paint()..color = _contorno;
  canvas.drawCircle(c + Offset(-r * 0.32, -r * 0.1), r * 0.1, eye);
  canvas.drawCircle(c + Offset(r * 0.32, -r * 0.1), r * 0.1, eye);
  final smile = Path()
    ..moveTo(c.dx - r * 0.35, c.dy + r * 0.2)
    ..quadraticBezierTo(c.dx, c.dy + r * 0.55, c.dx + r * 0.35, c.dy + r * 0.2);
  canvas.drawPath(
    smile,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.1
      ..strokeCap = StrokeCap.round
      ..color = _contorno,
  );
}

/// La luna en cuarto creciente, con su brillo.
void pintarLuna(Canvas canvas, Offset c, double r) {
  canvas.drawCircle(c, r * 1.6, Paint()..color = const Color(0x22FFF6C8));
  final moon = Path()..addOval(Rect.fromCircle(center: c, radius: r));
  final bite = Path()
    ..addOval(
      Rect.fromCircle(center: c + Offset(r * 0.5, -r * 0.25), radius: r * 0.85),
    );
  final crescent = Path.combine(PathOperation.difference, moon, bite);
  canvas.drawPath(crescent, Paint()..color = const Color(0xFFFFF1B0));
  canvas.drawPath(
    crescent,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.1
      ..color = _contorno,
  );
}
