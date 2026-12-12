import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_style.dart';
import '../resources/recursos.dart';

/// Íconos dibujados de la economía, con el mismo contorno marrón de los
/// personajes. Si más adelante hay ilustraciones, se reemplazan aquí.

/// Lámpara de aceite encendida (energía para jugar).
class LamparaIcon extends StatelessWidget {
  const LamparaIcon({super.key, this.size = 24, this.lit = true});

  final double size;

  /// Apagada se ve gris (sin Lámparas).
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final image = Image(
      image: Recursos.instance.imagen('assets/juegos/objetos/lampara.png'),
      width: size,
      height: size,
      fit: BoxFit.contain,
    );
    if (lit) return image;
    return Opacity(
      opacity: 0.45,
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          0.33, 0.33, 0.33, 0, 0, //
          0.33, 0.33, 0.33, 0, 0,
          0.33, 0.33, 0.33, 0, 0,
          0, 0, 0, 1, 0,
        ]),
        child: image,
      ),
    );
  }
}

/// Espiga de trigo (alimento).
class EspigaIcon extends StatelessWidget {
  const EspigaIcon({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _EspigaPainter());
}

class _EspigaPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final outline = Paint()
      ..color = PlayfulColors.outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.07
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = const Color(0xFFF2B84B);
    // Tallo.
    canvas.drawLine(
      Offset(s * 0.5, s * 0.95),
      Offset(s * 0.5, s * 0.3),
      outline,
    );
    // Granos: pares de óvalos inclinados y uno arriba.
    void grain(Offset c, double angle) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(angle);
      final r = Rect.fromCenter(
        center: Offset.zero,
        width: s * 0.2,
        height: s * 0.32,
      );
      canvas.drawOval(r, fill);
      canvas.drawOval(r, outline);
      canvas.restore();
    }

    for (var i = 0; i < 3; i++) {
      final y = s * (0.72 - i * 0.18);
      grain(Offset(s * 0.38, y), -0.6);
      grain(Offset(s * 0.62, y), 0.6);
    }
    grain(Offset(s * 0.5, s * 0.17), 0);
  }

  @override
  bool shouldRepaint(_EspigaPainter oldDelegate) => false;
}

/// Moneda de oro con una T (talento).
class TalentoIcon extends StatelessWidget {
  const TalentoIcon({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _TalentoPainter());
}

class _TalentoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final r = s * 0.44;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFFFC93C));
    canvas.drawCircle(c, r * 0.72, Paint()..color = const Color(0xFFF2A92B));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = PlayfulColors.outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.07,
    );
    final t = Paint()
      ..color = PlayfulColors.outline
      ..strokeWidth = s * 0.1
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(s * 0.35, s * 0.36), Offset(s * 0.65, s * 0.36), t);
    canvas.drawLine(Offset(s * 0.5, s * 0.36), Offset(s * 0.5, s * 0.68), t);
    // Brillo.
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.82),
      math.pi * 1.1,
      math.pi * 0.35,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.06
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_TalentoPainter oldDelegate) => false;
}

/// Huellita (Pasos).
class PasosIcon extends StatelessWidget {
  const PasosIcon({
    super.key,
    this.size = 24,
    this.color = const Color(0xFF8E6BD8),
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      Icon(Icons.pets, size: size, color: color);
}

/// Estrella de puntaje, con el dibujo del juego (contenido/…/iconos): dorada
/// si se ganó, gris si no.
class EstrellaIcon extends StatelessWidget {
  const EstrellaIcon({super.key, this.size = 24, this.ganada = true});

  final double size;
  final bool ganada;

  @override
  Widget build(BuildContext context) => Image(
    image: Recursos.instance.imagen(
      ganada
          ? 'assets/iconos/estrella.png'
          : 'assets/iconos/estrella-apagada.png',
    ),
    width: size,
    height: size,
    fit: BoxFit.contain,
  );
}

/// Las 3 estrellas de una partida o una parada: [cuantas] doradas y el resto
/// grises.
class TresEstrellas extends StatelessWidget {
  const TresEstrellas(
    this.cuantas, {
    super.key,
    this.size = 24,
    this.espacio = 2,
  });

  final int cuantas;
  final double size;
  final double espacio;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < 3; i++) ...[
        if (i > 0) SizedBox(width: espacio),
        EstrellaIcon(size: size, ganada: i < cuantas),
      ],
    ],
  );
}
