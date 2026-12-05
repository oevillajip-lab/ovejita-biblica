import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_style.dart';
import '../../core/interfaz/interfaz.dart';

/// Texto que se "escribe" letra por letra, como por arte de magia, con una
/// chispa dorada que sigue a la pluma. Es texto real (no imagen): se dibuja
/// con un contorno limpio y las letras que faltan se van mostrando.
///
/// `progress` va de 0 (nada escrito) a 1 (todo escrito); `sparkle` es un
/// reloj que avanza siempre, para que la chispa titile.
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
    final playful = AppStyleData.of(context).isPlayful;
    final chars = text.characters.toList();
    final n = chars.length;
    final pen = progress * n;

    final base = TextStyle(
      fontFamily: Interfaz.t('cover.magic_title.fredoka', 'Fredoka'),
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      letterSpacing: 1,
      height: 1.15,
    );
    double alpha(int i) => (pen - i).clamp(0.0, 1.0);

    // Niños: letras blancas con contorno oscuro (se leen de día y de noche).
    // Mayores: letras oscuras sobre el fondo blanco.
    final fill = playful ? Colors.white : const Color(0xFF3B2A1A);
    final strokeWidth = fontSize / 6.5;

    TextSpan spans({required bool stroke}) => TextSpan(
      children: [
        for (var i = 0; i < n; i++)
          TextSpan(
            text: chars[i],
            style: stroke
                ? base.copyWith(
                    foreground: Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = strokeWidth
                      ..strokeJoin = StrokeJoin.round
                      ..color = PlayfulColors.outline.withValues(
                        alpha: alpha(i),
                      ),
                  )
                : base.copyWith(color: fill.withValues(alpha: alpha(i))),
          ),
      ],
    );

    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            final painter = TextPainter(
              text: spans(stroke: false),
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
            )..layout(maxWidth: box.maxWidth);
            final caretIndex = pen.floor().clamp(0, n);
            final caret = painter.getOffsetForCaret(
              TextPosition(offset: caretIndex),
              Rect.zero,
            );
            final left = (box.maxWidth - painter.width) / 2;
            final writing = progress > 0 && progress < 1;
            return SizedBox(
              width: box.maxWidth,
              height: painter.height + 8,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  if (playful)
                    Text.rich(spans(stroke: true), textAlign: TextAlign.center),
                  Text.rich(spans(stroke: false), textAlign: TextAlign.center),
                  if (writing) ...[
                    Positioned(
                      left: left + caret.dx - 8,
                      top: caret.dy - 10,
                      child: _Spark(phase: sparkle * 10, size: 24),
                    ),
                    Positioned(
                      left: left + caret.dx - 18,
                      top: caret.dy + painter.height * 0.6,
                      child: _Spark(phase: sparkle * 13 + 1, size: 14),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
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
