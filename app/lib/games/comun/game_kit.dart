import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/resources/recursos.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Piezas comunes de los minijuegos animados.

const mundo = 'assets/juegos/mundo';

Widget spr(
  String name, {
  double? w,
  double? h,
  BoxFit fit = BoxFit.contain,
  String dir = mundo,
  Alignment alignment = Alignment.center,
}) => Image(
  image: Recursos.instance.imagen('$dir/$name.png'),
  width: w,
  height: h,
  fit: fit,
  alignment: alignment,
  gaplessPlayback: true,
  filterQuality: FilterQuality.medium,
);

/// Resultado de una partida con niveles.
///
/// [datos] son las cuentas de la partida (golpes, errores, corazones…), las
/// mismas de [MarcaDesafio]: el servidor las guarda y con ellas se arman
/// logros de hazaña («gana sin que la piedra te toque») sin compilar.
typedef RunFinished = void Function(
  int stars, {
  required int level,
  int espigas,
  int talentos,
  int lamps,
  Map<String, int> datos,
});

/// Marca de una partida de desafío: tiempo de juego en milisegundos (sin
/// pausas), puntos (honda), [extra] (líneas en bloques, piedras en la honda)
/// y si llegó al final (laberinto y memoria).
class MarcaDesafio {
  const MarcaDesafio({
    required this.ms,
    this.puntos = 0,
    this.extra = 0,
    this.completo = true,
    this.datos = const {},
  });

  final int ms;
  final int puntos;
  final int extra;
  final bool completo;

  /// Los demás datos de la partida (el servidor los revisa y los usa para
  /// desempatar): espigas, parejas, piezas, golpes, pedradas, ultima_ms.
  final Map<String, int> datos;
}

/// Termina una partida de desafío con su marca.
typedef DesafioTerminado = void Function(MarcaDesafio marca);

/// Reloj «m:ss» para los contadores.
String relojTexto(double segundos) {
  final s = segundos.floor().clamp(0, 359999);
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Multiplicador de dificultad por edad (niños más lento) y por nivel, con
/// tope para que nunca sea imposible.
double difficulty(int ageLevel, int level) {
  final age = const [0.7, 0.85, 1.0, 1.12][ageLevel.clamp(0, 3)];
  return age * (1 + math.min(level - 1, 24) * 0.045);
}

/// Contador de ancho fijo (no hace saltar la pantalla al cambiar el número).
class HudChip extends StatelessWidget {
  const HudChip({
    super.key,
    required this.icon,
    required this.text,
    this.width = 74,
  });

  final Widget icon;
  final String text;
  final double width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: 34,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    decoration: BoxDecoration(
      color: const Color(0xEEFFFBF0),
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: const Color(0xFF5D4037), width: 2),
    ),
    child: Row(
      children: [
        SizedBox(width: 22, height: 22, child: icon),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: Color(0xFF3E2723),
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    ),
  );
}

/// Corazones (fijos).
class HeartsChip extends StatelessWidget {
  const HeartsChip(this.hearts, {super.key, this.max = 3});
  final int hearts, max;

  @override
  Widget build(BuildContext context) => Container(
    height: 34,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    decoration: BoxDecoration(
      color: const Color(0xEEFFFBF0),
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: const Color(0xFF5D4037), width: 2),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < max; i++)
          Icon(
            i < hearts ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: const Color(0xFFE53935),
            size: 22,
          ),
      ],
    ),
  );
}

/// Cartel grande en el medio.
class GameBanner extends StatelessWidget {
  const GameBanner(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: TweenAnimationBuilder<double>(
      key: ValueKey(text),
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutBack,
      builder: (context, s, c) => Transform.scale(scale: s, child: c),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xEEFFFBF0),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF5D4037), width: 3),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: Color(0xFF3E2723),
          ),
        ),
      ),
    ),
  );
}

/// Pantalla de inicio de un juego: historia bíblica, consejos y botón.
class GameIntro extends StatelessWidget {
  const GameIntro({
    super.key,
    required this.title,
    required this.reference,
    required this.story,
    required this.tips,
    required this.onStart,
    this.background,
    this.art,
    this.level,
  });

  final String title, reference, story;
  final List<(IconData, String)> tips;
  final VoidCallback onStart;
  final String? background;
  final Widget? art;
  final int? level;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (background != null)
          Positioned.fill(
            child: Opacity(
              opacity: 0.85,
              child: Image(
                image: Recursos.instance.imagen(background!),
                fit: BoxFit.cover,
              ),
            ),
          ),
        SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xF2FFFBF0),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFF5D4037), width: 3),
                ),
                child: Column(
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF3E2723),
                      ),
                    ),
                    Text(
                      reference,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF8D6E63),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      story,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.35,
                        color: Color(0xFF3E2723),
                      ),
                    ),
                  ],
                ),
              ),
              if (art != null) ...[const SizedBox(height: 8), art!],
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xE6FFFFFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    for (final (icon, text) in tips)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Icon(icon, color: const Color(0xFF5D4037)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                text,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF3E2723),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              BotonServidor(
                id: 'comun.game_kit.play_arrow_rounded',
                child: FilledButton.icon(
                  onPressed: onStart,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    level != null
                        ? Interfaz.f(
                            'comun.game_kit.a_jugar_nivel',
                            '¡A jugar! · Nivel {1}',
                            [level],
                          )
                        : Interfaz.t('comun.game_kit.a_jugar', '¡A jugar!'),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF43A047),
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 30,
                      vertical: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Cielo animado de campo: degradé, sol que late, nubes y pájaros que pasan.
class FieldSky extends StatelessWidget {
  const FieldSky({super.key, required this.t, this.night = 0});

  /// Tiempo en segundos (para animar).
  final double t;

  /// 0 = día, 1 = noche.
  final double night;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _SkyPainter(t, night), size: Size.infinite);
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.t, this.night);
  final double t, night;

  @override
  void paint(Canvas c, Size s) {
    final top = Color.lerp(
      const Color(0xFF7FCBEF),
      const Color(0xFF1B2A55),
      night,
    )!;
    final bot = Color.lerp(
      const Color(0xFFDDF3FF),
      const Color(0xFF3C4F86),
      night,
    )!;
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bot],
        ).createShader(Offset.zero & s),
    );
    // Sol o luna.
    final sun = Offset(s.width * 0.82, s.height * 0.1);
    final r = s.width * 0.08 * (1 + math.sin(t * 2) * 0.03);
    c.drawCircle(
      sun,
      r * 1.6,
      Paint()
        ..color = (night > 0.5 ? Colors.white : const Color(0xFFFFE27A))
            .withValues(alpha: 0.25),
    );
    c.drawCircle(
      sun,
      r,
      Paint()
        ..color = night > 0.5
            ? const Color(0xFFF4F1D0)
            : const Color(0xFFFFCF3A),
    );
    c.drawCircle(
      sun,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFF5D4037),
    );
    // Nubes.
    final cloud = Paint()
      ..color = Colors.white.withValues(alpha: 0.9 - night * 0.5);
    for (var i = 0; i < 4; i++) {
      final x = ((t * (8 + i * 3) + i * 230) % (s.width + 200)) - 100;
      final y = s.height * (0.06 + i * 0.07);
      final w = s.width * (0.16 + (i % 2) * 0.06);
      c.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: w, height: w * 0.42),
        cloud,
      );
      c.drawOval(
        Rect.fromCenter(
          center: Offset(x + w * 0.25, y - w * 0.12),
          width: w * 0.6,
          height: w * 0.42,
        ),
        cloud,
      );
    }
    // Pájaros.
    final bird = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF5D4037);
    for (var i = 0; i < 3; i++) {
      final x = ((t * (30 + i * 8) + i * 140) % (s.width + 80)) - 40;
      final y = s.height * (0.18 + i * 0.04) + math.sin(t * 2 + i) * 6;
      final flap = math.sin(t * 10 + i) * 5;
      final p = Path()
        ..moveTo(x - 9, y - flap)
        ..quadraticBezierTo(x - 4, y - 6, x, y)
        ..quadraticBezierTo(x + 4, y - 6, x + 9, y - flap);
      c.drawPath(p, bird);
    }
  }

  @override
  bool shouldRepaint(covariant _SkyPainter old) => true;
}

/// Lluvia simple por encima de la escena.
class RainLayer extends StatelessWidget {
  const RainLayer({super.key, required this.t, this.amount = 1});
  final double t, amount;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(painter: _Rain(t, amount), size: Size.infinite),
  );
}

class _Rain extends CustomPainter {
  _Rain(this.t, this.amount);
  final double t, amount;

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = const Color(0x99D6ECFF)
      ..strokeWidth = 2;
    final n = (70 * amount).round();
    for (var i = 0; i < n; i++) {
      final x = (i * 97.0 + t * 40) % s.width;
      final y = (i * 53.0 + t * 700) % (s.height + 40) - 20;
      c.drawLine(Offset(x, y), Offset(x - 4, y + 14), p);
    }
  }

  @override
  bool shouldRepaint(covariant _Rain old) => true;
}

/// Botón redondo que avisa al apoyar y al soltar el dedo (para caminar
/// mientras se mantiene apretado).
class HoldButton extends StatefulWidget {
  const HoldButton({
    super.key,
    required this.icon,
    required this.onDown,
    this.onUp,
    this.color = const Color(0xFF5D7FA3),
    this.big = false,
    this.size,
  });

  final IconData icon;
  final VoidCallback onDown;
  final VoidCallback? onUp;
  final Color color;
  final bool big;
  final double? size;

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> {
  bool _down = false;

  void _set(bool v) {
    if (_down == v) return;
    setState(() => _down = v);
    v ? widget.onDown() : widget.onUp?.call();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size ?? (widget.big ? 78.0 : 66.0);
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? 0.9 : 1,
        duration: const Duration(milliseconds: 80),
        child: Container(
          width: s,
          height: s,
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [
              BoxShadow(
                color: Color(0x55000000),
                blurRadius: 6,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Icon(widget.icon, color: Colors.white, size: s * 0.5),
        ),
      ),
    );
  }
}

/// Globito corto encima de un personaje o de un peligro («¡OH!», «¡!»),
/// con los mismos colores de los carteles del juego. [latido] de 0 a 1
/// lo agranda un poco para llamar la atención.
class Globito extends StatelessWidget {
  const Globito(this.texto, {super.key, this.tamano = 20, this.latido = 0});

  final String texto;
  final double tamano;
  final double latido;

  @override
  Widget build(BuildContext context) => Transform.scale(
    scale: 1 + 0.12 * latido,
    child: Container(
      padding: EdgeInsets.symmetric(
        horizontal: tamano * 0.4,
        vertical: tamano * 0.12,
      ),
      decoration: BoxDecoration(
        color: const Color(0xEEFFFBF0),
        borderRadius: BorderRadius.circular(tamano),
        border: Border.all(color: const Color(0xFF5D4037), width: 2.5),
      ),
      child: Text(
        texto,
        maxLines: 1,
        style: TextStyle(
          fontSize: tamano,
          fontWeight: FontWeight.w900,
          color: const Color(0xFFC62828),
          height: 1.1,
        ),
      ),
    ),
  );
}
