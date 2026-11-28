import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// Dibujo provisional de la ovejita bípeda, hasta tener la animación en Rive.
///
/// Lana siempre blanca; cara, orejas, brazos y piernas con el tono de piel
/// elegido. Cuando llegue `ovejita.riv`, este widget se reemplaza por el
/// animado sin tocar las pantallas que lo usan.
class MascotAvatar extends StatelessWidget {
  const MascotAvatar({
    super.key,
    required this.skinColor,
    this.size = 180,
  });

  final Color skinColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 1.2,
      child: CustomPaint(painter: _SheepPainter(skinColor)),
    );
  }
}

class _SheepPainter extends CustomPainter {
  _SheepPainter(this.skin);

  final Color skin;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final outline = Paint()
      ..color = AppColors.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.012;
    final wool = Paint()..color = Colors.white;
    final skinPaint = Paint()..color = skin;
    final dark = Paint()..color = AppColors.textPrimary;

    // Sombra en el piso.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.96), width: w * 0.55, height: h * 0.05),
      Paint()..color = AppColors.goldSoft,
    );

    // Piernas.
    for (final x in [0.40, 0.60]) {
      final leg = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * (x - 0.05), h * 0.72, w * 0.10, h * 0.22),
        Radius.circular(w * 0.05),
      );
      canvas.drawRRect(leg, skinPaint);
    }

    // Brazos.
    for (final side in [-1.0, 1.0]) {
      final arm = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * (0.5 + side * 0.30), h * 0.60),
          width: w * 0.09,
          height: h * 0.20,
        ),
        Radius.circular(w * 0.045),
      );
      canvas.save();
      canvas.translate(w * (0.5 + side * 0.30), h * 0.60);
      canvas.rotate(side * -0.5);
      canvas.translate(-w * (0.5 + side * 0.30), -h * 0.60);
      canvas.drawRRect(arm, skinPaint);
      canvas.restore();
    }

    // Cuerpo de lana: varias nubes blancas.
    final body = Path();
    for (final p in const [
      [0.50, 0.62, 0.20],
      [0.36, 0.58, 0.13],
      [0.64, 0.58, 0.13],
      [0.38, 0.70, 0.13],
      [0.62, 0.70, 0.13],
      [0.50, 0.74, 0.14],
    ]) {
      body.addOval(Rect.fromCircle(center: Offset(w * p[0], h * p[1]), radius: w * p[2]));
    }
    // Primero el contorno y encima el relleno: solo queda visible el borde exterior.
    canvas.drawPath(body, outline..strokeWidth = w * 0.024);
    canvas.drawPath(body, wool);

    // Orejas.
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(w * (0.5 + side * 0.22), h * 0.30);
      canvas.rotate(side * 0.6);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: w * 0.20, height: w * 0.09),
        skinPaint,
      );
      canvas.restore();
    }

    // Cara.
    final face = Rect.fromCenter(center: Offset(w * 0.5, h * 0.33), width: w * 0.36, height: w * 0.40);
    canvas.drawOval(face, skinPaint);

    // Mechón de lana sobre la frente.
    final tuft = Path();
    for (final p in const [[0.42, 0.17], [0.50, 0.15], [0.58, 0.17]]) {
      tuft.addOval(Rect.fromCircle(center: Offset(w * p[0], h * p[1]), radius: w * 0.07));
    }
    canvas.drawPath(tuft, outline);
    canvas.drawPath(tuft, wool);

    // Ojos con brillo.
    for (final x in [0.43, 0.57]) {
      canvas.drawCircle(Offset(w * x, h * 0.33), w * 0.05, wool);
      canvas.drawCircle(Offset(w * x, h * 0.33), w * 0.035, dark);
      canvas.drawCircle(Offset(w * (x + 0.01), h * 0.32), w * 0.012, wool);
    }

    // Sonrisa.
    final smile = Path()
      ..moveTo(w * 0.45, h * 0.40)
      ..quadraticBezierTo(w * 0.5, h * 0.44, w * 0.55, h * 0.40);
    canvas.drawPath(
      smile,
      Paint()
        ..color = skin.computeLuminance() < 0.15 ? AppColors.goldSoft : AppColors.textPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.015
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_SheepPainter oldDelegate) => oldDelegate.skin != skin;
}

/// Convierte "#RRGGBB" en un Color.
Color colorFromHex(String hex) {
  final value = int.parse(hex.replaceFirst('#', ''), radix: 16);
  return Color(0xFF000000 | value);
}
