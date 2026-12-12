import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_style.dart';

/// Texto que va directo sobre la escena animada (sin tarjeta detrás).
///
/// Regla de colores: siempre contraste. Como la escena puede ser de día
/// (clara) o de noche (oscura), en el estilo colorido el texto es blanco con
/// contorno oscuro, que se lee en los dos casos. En el estilo minimalista el
/// fondo es claro, así que el texto es oscuro.
class SceneText extends StatelessWidget {
  const SceneText(
    this.text, {
    super.key,
    this.fontSize = 22,
    this.fontWeight = FontWeight.w700,
    this.textAlign = TextAlign.center,
    this.letterSpacing,
    this.height,
  });

  final String text;
  final double fontSize;
  final FontWeight fontWeight;
  final TextAlign textAlign;
  final double? letterSpacing;
  final double? height;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) =>
        _texto(context, _sinCortar(context, box.maxWidth)),
  );

  /// Tamaño con el que la palabra más larga entra en [ancho]: un nombre puede
  /// ir en dos renglones, pero nunca «Rompecabe / zas».
  double _sinCortar(BuildContext context, double ancho) {
    if (!ancho.isFinite || ancho <= 0) return fontSize;
    final estilo = TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
    );
    final escala = MediaQuery.textScalerOf(context);
    var mayor = 0.0;
    for (final palabra in text.split(RegExp(r'\s+'))) {
      final medida = TextPainter(
        text: TextSpan(text: palabra, style: estilo),
        textDirection: TextDirection.ltr,
        textScaler: escala,
      )..layout();
      if (medida.width > mayor) mayor = medida.width;
    }
    // Un poco de margen para el contorno.
    final cabe = ancho - (fontSize / 7).clamp(2.5, 6.0) * 2;
    return mayor > cabe ? fontSize * cabe / mayor : fontSize;
  }

  Widget _texto(BuildContext context, double fontSize) {
    final base = TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: height,
    );
    if (!AppStyleData.of(context).isPlayful) {
      return Text(
        text,
        textAlign: textAlign,
        style: base.copyWith(color: AppColors.textPrimary),
      );
    }
    final stroke = (fontSize / 7).clamp(2.5, 6.0);
    return Stack(
      children: [
        Text(
          text,
          textAlign: textAlign,
          style: base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = stroke
              ..strokeJoin = StrokeJoin.round
              ..color = PlayfulColors.outline,
          ),
        ),
        Text(
          text,
          textAlign: textAlign,
          style: base.copyWith(color: Colors.white),
        ),
      ],
    );
  }
}
