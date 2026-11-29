import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_style.dart';

/// Título grande. En el estilo colorido cada letra tiene un color distinto
/// con contorno oscuro; en el minimalista es texto oscuro sobrio.
class PlayfulTitle extends StatelessWidget {
  const PlayfulTitle(this.text, {super.key, this.size = 44});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (!AppStyleData.of(context).isPlayful) {
      return Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: size * 0.7,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      );
    }
    var i = 0;
    final spans = <InlineSpan>[];
    for (final ch in text.characters) {
      final color = ch.trim().isEmpty
          ? Colors.transparent
          : PlayfulColors.cycle[i++ % PlayfulColors.cycle.length];
      spans.add(
        TextSpan(
          text: ch,
          style: TextStyle(color: color),
        ),
      );
    }
    final base = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w700,
      height: 1.05,
    );
    return Stack(
      alignment: Alignment.center,
      children: [
        // Contorno.
        Text.rich(
          TextSpan(text: text),
          textAlign: TextAlign.center,
          style: base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = size * 0.16
              ..strokeJoin = StrokeJoin.round
              ..color = PlayfulColors.outline,
          ),
        ),
        Text.rich(
          TextSpan(children: spans),
          textAlign: TextAlign.center,
          style: base,
        ),
      ],
    );
  }
}
