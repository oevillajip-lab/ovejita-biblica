import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_style.dart';
import 'astros.dart';
import '../theme/temas.dart';

/// Momento del día para la escena.
enum DayPhase {
  day,
  night;

  /// Para capturas y pruebas: fuerza el día o la noche.
  static DayPhase? debugOverride;

  /// De 19:00 a 5:59 es de noche (según la hora del teléfono).
  static DayPhase now() {
    if (debugOverride != null) return debugOverride!;
    final h = DateTime.now().hour;
    return (h >= 19 || h < 6) ? night : day;
  }
}

/// Fondo de pantalla según el estilo.
///
/// Niños: una escena viva. De día, cielo celeste con sol, nubes que pasan,
/// pajaritos volando y mariposas sobre el pasto. De noche, cielo oscuro con
/// luna, estrellas que titilan y luciérnagas. Jóvenes y adultos: blanco.
class AppBackground extends StatefulWidget {
  const AppBackground({
    super.key,
    required this.child,
    this.showHills = true,
    this.phase,
  });

  final Widget child;

  /// Colinas de pasto abajo (en pantallas de formularios se ocultan).
  final bool showHills;

  /// Forzar día o noche (para pruebas). Si es null, se usa la hora del teléfono.
  final DayPhase? phase;

  @override
  State<AppBackground> createState() => _AppBackgroundState();
}

class _AppBackgroundState extends State<AppBackground>
    with SingleTickerProviderStateMixin {
  // Un ciclo largo: todas las animaciones se calculan a partir del tiempo.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 120),
  )..repeat();

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!AppStyleData.of(context).isPlayful) {
      return ColoredBox(color: AppColors.background, child: widget.child);
    }
    final phase = widget.phase ?? DayPhase.now();
    final halo = Halo.sombras(context, oscuro: phase == DayPhase.night);
    return FondoEscena(
      oscuro: phase == DayPhase.night,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _clock,
                builder: (context, _) => CustomPaint(
                  painter: _ScenePainter(
                    seconds: _clock.value * 120,
                    phase: phase,
                    showHills: widget.showHills,
                  ),
                ),
              ),
            ),
          ),
          if (halo == null)
            widget.child
          else
            DefaultTextStyle.merge(
              style: TextStyle(shadows: halo),
              child: widget.child,
            ),
        ],
      ),
    );
  }
}

/// El borde de la letra que va sobre el cielo. Se pone una sola vez en el
/// fondo y lo toman todos los textos de adentro que no traen sombra propia:
/// una letra oscura sobre el cielo de noche igual se lee, y dentro de una
/// tarjeta blanca el borde claro no se nota. Los botones y las tarjetas de
/// Material arman su propia letra y no lo llevan. Colores y grosor en
/// temas.json; cada pantalla puede forzarlo o sacarlo (interfaz.json →
/// pantallas → "halo": true / false).
class Halo extends InheritedWidget {
  const Halo({super.key, required this.forzado, required super.child});

  /// Para la letra clara (blanca sobre un color): no lleva el borde, que
  /// solo la engordaría. Va en su estilo: `shadows: Halo.sin`.
  static const sin = <Shadow>[];

  /// true: siempre; false: nunca; null: lo de temas.json.
  final bool? forzado;

  static List<Shadow>? sombras(BuildContext context, {required bool oscuro}) {
    final forzado = context.dependOnInheritedWidgetOfExactType<Halo>()?.forzado;
    if (forzado == false) return null;
    final temas = Temas.instancia;
    final color =
        (oscuro ? temas.nocheHalo : temas.diaHalo) ??
        (forzado == true
            ? (oscuro ? const Color(0xF2FFFFFF) : const Color(0xCC000000))
            : null);
    if (color == null) return null;
    final g = oscuro ? temas.nocheHaloGrosor : temas.diaHaloGrosor;
    return [
      for (final (dx, dy) in const [
        (1.0, 0.0),
        (-1.0, 0.0),
        (0.0, 1.0),
        (0.0, -1.0),
        (0.7, 0.7),
        (-0.7, 0.7),
        (0.7, -0.7),
        (-0.7, -0.7),
      ])
        Shadow(
          color: color,
          offset: Offset(dx * g, dy * g),
          blurRadius: g * 0.3,
        ),
    ];
  }

  @override
  bool updateShouldNotify(Halo oldWidget) => oldWidget.forzado != forzado;
}

/// Dice a los textos de adentro si la escena de atrás es oscura (niños, de
/// noche). Las tarjetas son blancas y no cambian; solo el texto que va
/// directo sobre el fondo usa [TextoFondo].
class FondoEscena extends InheritedWidget {
  const FondoEscena({super.key, required this.oscuro, required super.child});

  final bool oscuro;

  /// Si no encuentra la escena (el texto se arma con el contexto de la
  /// pantalla, que queda por encima del fondo), usa la hora: las pantallas
  /// con fondo de escena siguen el día y la noche del teléfono.
  static bool oscuroEn(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FondoEscena>()?.oscuro ??
      DayPhase.now() == DayPhase.night;

  @override
  bool updateShouldNotify(FondoEscena oldWidget) => oldWidget.oscuro != oscuro;
}

/// Regla de contraste para el texto que va directo sobre el fondo (sin
/// tarjeta): fondo claro, letra oscura; fondo oscuro (la noche de los
/// niños), letra clara.
abstract final class TextoFondo {
  static bool _noche(BuildContext context) =>
      AppStyleData.of(context).isPlayful && FondoEscena.oscuroEn(context);

  /// Títulos y textos principales.
  static Color fuerte(BuildContext context) {
    if (_noche(context)) return Temas.instancia.nocheTexto;
    return AppStyleData.of(context).isPlayful
        ? PlayfulColors.outline
        : AppColors.textPrimary;
  }

  /// Textos secundarios (versión, aclaraciones).
  static Color suave(BuildContext context) => _noche(context)
      ? Temas.instancia.nocheTextoSuave
      : AppColors.textSecondary;
}

class _ScenePainter extends CustomPainter {
  _ScenePainter({
    required this.seconds,
    required this.phase,
    required this.showHills,
  });

  final double seconds;
  final DayPhase phase;
  final bool showHills;

  bool get night => phase == DayPhase.night;

  static const _outline = PlayfulColors.outline;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final t = seconds;

    // Cielo.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: night
              ? const [Color(0xFF16213E), Color(0xFF3B4F7D)]
              : const [PlayfulColors.skyTop, PlayfulColors.skyBottom],
        ).createShader(Offset.zero & size),
    );

    if (night) {
      _stars(canvas, w, h, t);
      pintarLuna(canvas, Offset(w * 0.8, h * 0.15), w * 0.075);
    } else {
      pintarSol(canvas, Offset(w * 0.82, h * 0.15), w * 0.075, t);
    }

    // Nubes que pasan a distintas velocidades.
    final cloud = Paint()
      ..color = night ? const Color(0x55FFFFFF) : const Color(0xF2FFFFFF);
    for (final c in const [
      [0.10, 0.07, 0.065, 9.0],
      [0.55, 0.15, 0.05, 6.0],
      [0.85, 0.24, 0.04, 4.5],
      [0.30, 0.30, 0.035, 3.5],
    ]) {
      final s = w * c[2];
      final span = w + s * 4;
      final x = ((c[0] * span + t * c[3]) % span) - s * 2;
      _cloud(canvas, Offset(x, h * c[1]), s, cloud);
    }

    if (!night) _birds(canvas, w, h, t);

    if (showHills) {
      final back = Path()
        ..moveTo(0, h * 0.62)
        ..quadraticBezierTo(w * 0.25, h * 0.52, w * 0.55, h * 0.6)
        ..quadraticBezierTo(w * 0.8, h * 0.66, w, h * 0.56)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(
        back,
        Paint()
          ..color = night ? const Color(0xFF2E5E34) : PlayfulColors.grassDark,
      );
      final front = Path()
        ..moveTo(0, h * 0.7)
        ..quadraticBezierTo(w * 0.4, h * 0.62, w, h * 0.7)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(
        front,
        Paint()..color = night ? const Color(0xFF3F7A3C) : PlayfulColors.grass,
      );

      if (night) {
        _fireflies(canvas, w, h, t);
      } else {
        _butterflies(canvas, w, h, t);
      }
    }
  }

  void _cloud(Canvas canvas, Offset c, double s, Paint paint) {
    for (final p in const [
      [-0.9, 0.15, 0.55],
      [-0.35, -0.2, 0.75],
      [0.35, -0.1, 0.65],
      [0.9, 0.2, 0.5],
      [0.0, 0.25, 0.6],
    ]) {
      canvas.drawCircle(c + Offset(p[0] * s, p[1] * s), p[2] * s, paint);
    }
  }

  void _stars(Canvas canvas, double w, double h, double t) {
    final rnd = math.Random(7);
    for (var i = 0; i < 40; i++) {
      final p = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h * 0.55);
      final twinkle =
          0.4 +
          0.6 * (0.5 + 0.5 * math.sin(t * (1 + rnd.nextDouble() * 2) + i));
      canvas.drawCircle(
        p,
        1 + rnd.nextDouble() * 1.8,
        Paint()..color = Colors.white.withValues(alpha: twinkle),
      );
    }
  }

  void _birds(Canvas canvas, double w, double h, double t) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = _outline;
    // Una bandada de 3 cruza la pantalla cada 30 segundos.
    final cycle = (t % 30) / 30;
    final baseX = -60 + cycle * (w + 120);
    final baseY = h * 0.2 + math.sin(t * 0.8) * 10;
    for (final b in const [
      [0.0, 0.0],
      [-28.0, 14.0],
      [-50.0, -6.0],
    ]) {
      final x = baseX + b[0];
      final y = baseY + b[1];
      final flap = math.sin(t * 9 + b[0]) * 5;
      final s = 9.0;
      final path = Path()
        ..moveTo(x - s, y - flap)
        ..quadraticBezierTo(x - s * 0.5, y - s * 0.6 - flap * 0.3, x, y)
        ..quadraticBezierTo(
          x + s * 0.5,
          y - s * 0.6 - flap * 0.3,
          x + s,
          y - flap,
        );
      canvas.drawPath(path, paint);
    }
  }

  void _butterflies(Canvas canvas, double w, double h, double t) {
    for (final b in const [
      [0.2, 0.72, 0.13, 0xFFF48FB1],
      [0.75, 0.78, 0.09, 0xFFFFD54A],
    ]) {
      final x = w * b[0] + math.sin(t * b[2] * 6) * w * 0.12;
      final y = h * b[1] + math.sin(t * 1.7 + b[0] * 10) * 14;
      final flap = 0.35 + 0.65 * math.sin(t * 14 + b[0] * 10).abs();
      final color = Color(b[3].toInt());
      final wing = Paint()..color = color;
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = _outline;
      for (final side in [-1.0, 1.0]) {
        final r = Rect.fromCenter(
          center: Offset(x + side * 7 * flap, y - 3),
          width: 13 * flap,
          height: 13,
        );
        canvas.drawOval(r, wing);
        canvas.drawOval(r, line);
        final r2 = Rect.fromCenter(
          center: Offset(x + side * 5 * flap, y + 6),
          width: 9 * flap,
          height: 9,
        );
        canvas.drawOval(r2, wing);
        canvas.drawOval(r2, line);
      }
      canvas.drawLine(
        Offset(x, y - 7),
        Offset(x, y + 9),
        line..strokeWidth = 2.4,
      );
    }
  }

  void _fireflies(Canvas canvas, double w, double h, double t) {
    final rnd = math.Random(3);
    for (var i = 0; i < 9; i++) {
      final bx = rnd.nextDouble() * w;
      final by = h * (0.66 + rnd.nextDouble() * 0.28);
      final p = Offset(
        bx + math.sin(t * 0.7 + i) * 18,
        by + math.cos(t * 0.9 + i * 2) * 12,
      );
      final glow = 0.5 + 0.5 * math.sin(t * 2.5 + i * 1.3);
      canvas.drawCircle(
        p,
        9,
        Paint()..color = const Color(0xFFFFF59D).withValues(alpha: 0.18 * glow),
      );
      canvas.drawCircle(
        p,
        3,
        Paint()
          ..color = const Color(0xFFFFF59D).withValues(alpha: 0.6 + 0.4 * glow),
      );
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.seconds != seconds ||
      old.phase != phase ||
      old.showHills != showHills;
}
