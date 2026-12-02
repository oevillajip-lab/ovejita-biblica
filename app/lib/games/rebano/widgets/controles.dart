// Junta tu rebaño: joystick, botón de juntar y niveles.
part of '../rebano_game.dart';

/// Joystick: un círculo blanco con la palanquita.
class _Joystick extends StatelessWidget {
  const _Joystick({
    required this.centro,
    required this.radio,
    required this.palanca,
  });

  final Offset centro;
  final double radio;
  final Offset palanca;

  @override
  Widget build(BuildContext context) => Positioned(
    left: centro.dx - radio,
    top: centro.dy - radio,
    width: radio * 2,
    height: radio * 2,
    child: IgnorePointer(
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0x33FFFFFF),
                border: Border.all(color: const Color(0xCCFFFFFF), width: 3),
              ),
            ),
          ),
          Positioned(
            left: radio * (1 + palanca.dx * 0.55) - radio * 0.42,
            top: radio * (1 + palanca.dy * 0.55) - radio * 0.42,
            width: radio * 0.84,
            height: radio * 0.84,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xEEFFFFFF),
                boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 6)],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Botón para juntar: se resalta cuando hay una oveja cerca y el anillo de
/// energía se llena mientras lo mantienes.
class _BotonJuntar extends StatelessWidget {
  const _BotonJuntar({
    required this.centro,
    required this.radio,
    required this.carga,
    required this.listo,
    required this.apretado,
    required this.latido,
  });

  final Offset centro;
  final double radio;
  final double carga;
  final bool listo;
  final bool apretado;
  final double latido;

  @override
  Widget build(BuildContext context) {
    final escala = apretado ? 0.92 : (listo ? 1 + 0.04 * latido : 1.0);
    return Positioned(
      left: centro.dx - radio * 1.25,
      top: centro.dy - radio * 1.25,
      width: radio * 2.5,
      height: radio * 2.5,
      child: IgnorePointer(
        child: Transform.scale(
          scale: escala,
          child: CustomPaint(
            painter: _AnilloPainter(carga: carga, listo: listo),
            child: Padding(
              padding: EdgeInsets.all(radio * 0.25),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: listo
                      ? const Color(0xFFFFF6CF)
                      : const Color(0xCCFFFFFF),
                  border: Border.all(
                    color: listo
                        ? const Color(0xFFF2B630)
                        : const Color(0xFF8D7A66),
                    width: 3,
                  ),
                  boxShadow: listo
                      ? const [
                          BoxShadow(color: Color(0x88FFD54F), blurRadius: 14),
                        ]
                      : null,
                ),
                child: Padding(
                  padding: EdgeInsets.all(radio * 0.28),
                  child: Opacity(
                    opacity: listo ? 1 : 0.55,
                    child: spr('oveja-1'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnilloPainter extends CustomPainter {
  _AnilloPainter({required this.carga, required this.listo});

  final double carga;
  final bool listo;

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 5;
    canvas.drawCircle(
      centro,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..color = listo ? const Color(0x66FFFFFF) : const Color(0x33FFFFFF),
    );
    if (carga <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: centro, radius: r),
      -math.pi / 2,
      math.pi * 2 * carga.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..shader = const SweepGradient(
          colors: [Color(0xFFFFE066), Color(0xFFFFB300), Color(0xFFFFE066)],
        ).createShader(Rect.fromCircle(center: centro, radius: r)),
    );
  }

  @override
  bool shouldRepaint(_AnilloPainter old) =>
      old.carga != carga || old.listo != listo;
}

/// Los 3 niveles de la partida: llenos los que ya se completaron.
class _Niveles extends StatelessWidget {
  const _Niveles({required this.hechos});

  final int hechos;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xEEFFFBF0),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF5D4037), width: 2),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < hechos
                    ? const Color(0xFFFFC93C)
                    : const Color(0xFFE6DCCB),
                border: Border.all(color: const Color(0xFF5D4037), width: 1.5),
              ),
            ),
          ),
      ],
    ),
  );
}
