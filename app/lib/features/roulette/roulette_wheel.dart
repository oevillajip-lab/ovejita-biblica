import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_style.dart';
import 'roulette_category.dart';
import '../../core/ui/icono_juego.dart';

/// Ruleta de colores. `angle` es el giro actual (radianes). La flecha está
/// arriba; `categoryAt` dice qué categoría queda bajo la flecha.
class RouletteWheel extends StatelessWidget {
  const RouletteWheel({
    super.key,
    required this.angle,
    required this.done,
    this.size = 300,
  });

  final double angle;

  /// Categorías ya ganadas (se marcan con una corona).
  final Set<String> done;
  final double size;

  static double get slice => 2 * math.pi / RouletteCategory.all.length;

  /// Categoría bajo la flecha para un giro dado.
  static RouletteCategory categoryAt(double angle) {
    final n = RouletteCategory.all.length;
    // La porción i ocupa [i*slice, (i+1)*slice) medida desde arriba, en
    // sentido horario, antes de girar.
    final a = ((-angle) % (2 * math.pi) + 2 * math.pi) % (2 * math.pi);
    return RouletteCategory.all[(a / slice).floor() % n];
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size + 24,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: 20,
            child: Transform.rotate(
              angle: angle,
              child: SizedBox(
                width: size,
                height: size,
                child: Stack(
                  children: [
                    CustomPaint(
                      size: Size.square(size),
                      painter: _WheelPainter(),
                    ),
                    for (final (i, c) in RouletteCategory.all.indexed)
                      _label(i, c),
                  ],
                ),
              ),
            ),
          ),
          // Flecha fija arriba.
          CustomPaint(size: const Size(40, 44), painter: _ArrowPainter()),
        ],
      ),
    );
  }

  Widget _label(int i, RouletteCategory c) {
    final mid = (i + 0.5) * slice - math.pi / 2;
    final r = size * 0.31;
    final center = Offset(
      size / 2 + r * math.cos(mid),
      size / 2 + r * math.sin(mid),
    );
    const w = 90.0;
    const h = 60.0;
    return Positioned(
      left: center.dx - w / 2,
      top: center.dy - h / 2,
      width: w,
      height: h,
      child: Transform.rotate(
        angle: mid + math.pi / 2,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            done.contains(c.id)
                ? const IconoJuego(IconoJuego.copa, size: 28)
                : Icon(c.icon, color: Colors.white, size: 26),
            Text(
              c.shortName,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
                shadows: [
                  Shadow(
                    color: PlayfulColors.outline,
                    blurRadius: 3,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final rect = Rect.fromCircle(center: c, radius: r - 3);
    final slice = RouletteWheel.slice;
    for (final (i, cat) in RouletteCategory.all.indexed) {
      final start = i * slice - math.pi / 2;
      canvas.drawArc(rect, start, slice, true, Paint()..color = cat.color);
      canvas.drawArc(
        rect,
        start,
        slice,
        true,
        Paint()
          ..color = PlayfulColors.outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    canvas.drawCircle(
      c,
      r - 3,
      Paint()
        ..color = PlayfulColors.outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
    canvas.drawCircle(c, r * 0.14, Paint()..color = Colors.white);
    canvas.drawCircle(
      c,
      r * 0.14,
      Paint()
        ..color = PlayfulColors.outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(_WheelPainter oldDelegate) => false;
}

class _ArrowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(4, 2)
      ..lineTo(size.width - 4, 2)
      ..lineTo(size.width / 2, size.height - 2)
      ..close();
    canvas.drawPath(path, Paint()..color = PlayfulColors.yellow);
    canvas.drawPath(
      path,
      Paint()
        ..color = PlayfulColors.outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ArrowPainter oldDelegate) => false;
}
