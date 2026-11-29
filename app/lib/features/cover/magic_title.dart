import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_style.dart';

/// Texto que se "escribe" letra por letra, como por arte de magia: cada letra
/// aparece con un pequeño salto y una chispa dorada sigue a la pluma.
///
/// `progress` va de 0 (nada escrito) a 1 (todo escrito); `sparkle` es un
/// reloj que avanza siempre, para que las chispas titilen.
class MagicTitle extends StatelessWidget {
  const MagicTitle({
    super.key,
    required this.text,
    required this.progress,
    required this.sparkle,
    this.fontSize = 30,
  });

  final String text;
  final double progress;
  final double sparkle;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final chars = text.characters.toList();
    final n = chars.length;
    // Cuánto "avanzó la pluma" en letras (con decimales).
    final pen = progress * (n + 1);
    final playful = AppStyleData.of(context).isPlayful;

    final style = TextStyle(
      fontFamily: 'Fredoka',
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.5,
      color: Colors.white,
      shadows: const [
        Shadow(color: PlayfulColors.outline, offset: Offset(0, 2.5)),
        Shadow(color: PlayfulColors.outline, offset: Offset(2, 0)),
        Shadow(color: PlayfulColors.outline, offset: Offset(-2, 0)),
        Shadow(color: PlayfulColors.outline, offset: Offset(0, -2)),
        Shadow(color: PlayfulColors.outline, offset: Offset(1.5, 1.5)),
        Shadow(color: PlayfulColors.outline, offset: Offset(-1.5, 1.5)),
      ],
    );

    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < n; i++)
                _Letter(
                  char: chars[i],
                  style: style,
                  // 0 = sin escribir, 1 = escrita del todo.
                  t: (pen - i).clamp(0.0, 1.0),
                  isPen: pen >= i && pen < i + 1 && progress < 1,
                  sparkle: sparkle,
                  index: i,
                  glow: playful,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Letter extends StatelessWidget {
  const _Letter({
    required this.char,
    required this.style,
    required this.t,
    required this.isPen,
    required this.sparkle,
    required this.index,
    required this.glow,
  });

  final String char;
  final TextStyle style;
  final double t;
  final bool isPen;
  final double sparkle;
  final int index;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final appear = Curves.easeOutBack.transform(t);
    // Cuando ya está todo escrito, un brillo recorre las letras de vez en cuando.
    final wave = math.max(0.0, math.sin(sparkle * 2.2 - index * 0.35));
    final shimmer = t >= 1 ? math.pow(wave, 12).toDouble() : 0.0;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - appear) * 14 - shimmer * 3),
            child: Transform.scale(
              scale: 0.4 + 0.6 * appear + shimmer * 0.08,
              child: Text(
                char,
                style: shimmer > 0.05
                    ? style.copyWith(
                        color: Color.lerp(
                          Colors.white,
                          PlayfulColors.yellow,
                          shimmer,
                        ),
                      )
                    : style,
              ),
            ),
          ),
        ),
        if (isPen && char.trim().isNotEmpty)
          Positioned(
            top: -10,
            right: -12,
            child: _Spark(phase: sparkle * 10 + index, size: 22),
          ),
        if (isPen && char.trim().isNotEmpty)
          Positioned(
            bottom: -4,
            left: -8,
            child: _Spark(phase: sparkle * 13 + index * 2, size: 14),
          ),
      ],
    );
  }
}

/// Chispa de 4 puntas que titila.
class _Spark extends StatelessWidget {
  const _Spark({required this.phase, required this.size});

  final double phase;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = 0.6 + 0.4 * (0.5 + 0.5 * math.sin(phase));
    return IgnorePointer(
      child: Transform.rotate(
        angle: phase * 0.3,
        child: CustomPaint(
          size: Size.square(size * s),
          painter: _SparkPainter(),
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = PlayfulColors.yellow);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFB8860B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_SparkPainter oldDelegate) => false;
}
