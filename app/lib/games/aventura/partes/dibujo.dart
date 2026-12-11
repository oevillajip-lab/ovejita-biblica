// Aventura: el mundo en pantalla (dos capas, cosas animadas y la ovejita),
// el minimapa y los controles.
part of '../aventura_game.dart';

/// Anima un dibujo quieto: gelatina (se estira y aplasta), gira, late,
/// flota o tiembla. Apoyado abajo, así no se despega del piso.
class _Animado extends StatelessWidget {
  const _Animado({required this.anim, required this.t, required this.child});

  final String anim;
  final double t;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (anim) {
    'gelatina' => Transform(
      alignment: Alignment.bottomCenter,
      transform: Matrix4.diagonal3Values(
        1 + 0.07 * math.sin(t * 7),
        1 - 0.07 * math.sin(t * 7),
        1,
      ),
      child: child,
    ),
    'gira' => Transform.rotate(angle: -t * 4, child: child),
    'late' => Transform.scale(
      alignment: Alignment.bottomCenter,
      scale: 1 + 0.05 * math.sin(t * 5).abs(),
      child: child,
    ),
    'flota' => Transform.translate(
      offset: Offset(0, math.sin(t * 2.5) * 5),
      child: child,
    ),
    'tiembla' => Transform.translate(
      offset: Offset(math.sin(t * 40) * 1.5, 0),
      child: child,
    ),
    _ => child,
  };
}

extension _AventuraDibujo on _AventuraGameState {
  Widget _dibujoDe(_Objeto o, double t, double alto) {
    final d = o.dibujo;
    if (d == 'icono:espiga') return Juntables.icono(Juntable.espiga, alto);
    if (d == 'icono:talento') return Juntables.icono(Juntable.talento, alto);
    if (d.startsWith('codigo:')) {
      return CustomPaint(
        painter: switch (d) {
          'codigo:fuego' => _FuegoPintor(t),
          'codigo:tiniebla' => _TinieblaPintor(t),
          _ => _VientoPintor(t),
        },
      );
    }
    return GameImage('assets/juegos/$d.png', alignment: Alignment.bottomCenter);
  }

  Widget _mundo(String personaje) {
    final h = _caja.height, w = _caja.width;
    final cam = math.max(-0.4, _px - (w / h) * 0.33);
    double sx(double x) => (x - cam) * h;
    final cielo =
        _datos.cielos[_nivel.cielo] ??
        _Cielo(const {'arriba': '#52B2E4', 'abajo': '#CDEEFF'});
    final suelo = _datos.suelos[_nivel.suelo] ?? _Suelo(const {});
    final aspecto = _aspectoFondo;

    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned.fill(
          child: CustomPaint(painter: _CieloPintor(cielo, _reloj)),
        ),
        // Fondo del mundo: una sola imagen que se repite y va más lento.
        if (aspecto != null)
          for (
            var x = -((cam * h * 0.3) % (h * aspecto));
            x < w;
            x += h * aspecto
          )
            Positioned(
              left: x,
              top: 0,
              width: h * aspecto + 1,
              height: h,
              child: GameImage(_nivel.fondo, fit: BoxFit.fill),
            ),
        // Franja de paisaje sin cielo, apoyada sobre el suelo.
        if ((_nivel.franja, _aspectoFranja) case (final f?, final a?))
          for (
            var x = -((cam * h * 0.4) % (h * _nivel.altoFranja * a));
            x < w;
            x += h * _nivel.altoFranja * a
          )
            Positioned(
              left: x,
              top: h * (0.82 - _nivel.altoFranja),
              width: h * _nivel.altoFranja * a + 1,
              height: h * _nivel.altoFranja,
              child: GameImage(f, fit: BoxFit.fill),
            ),
        if (_nivel.tinte case final c?)
          Positioned.fill(child: ColoredBox(color: c)),
        Positioned.fill(
          child: CustomPaint(
            painter: _SueloPintor(
              tramos: _tramos,
              agua: _agua,
              plats: _plats,
              suelo: suelo,
              cam: cam,
              t: _reloj,
            ),
          ),
        ),
        for (final c in _cosas)
          if (!c.fuera &&
              sx(c.x + c.obj.ancho) > -20 &&
              sx(c.x - c.obj.ancho) < w + 20)
            Positioned(
              left: sx(c.x) - c.obj.ancho * h / 2,
              top: c.y * h - c.obj.alto * h,
              width: c.obj.ancho * h,
              height: c.obj.alto * h,
              child: Transform.flip(
                flipX: c.obj.camina > 0 && c.dir > 0,
                child: _Animado(
                  anim: c.obj.anim,
                  t: _reloj + c.fase,
                  child: _dibujoDe(c.obj, _reloj + c.fase, c.obj.alto * h),
                ),
              ),
            ),
        // Sombra en el piso.
        if (_piso(_px) case final p?)
          Positioned(
            left: sx(_px) - h * 0.045,
            top: p * h - h * 0.008,
            width: h * 0.09,
            height: h * 0.016,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(
                  alpha: (0.22 - (p - _py) * 0.5).clamp(0.05, 0.22),
                ),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
        Positioned(
          left: sx(_px) - h * 0.09,
          top: _py * h - h * 0.127,
          width: h * 0.18,
          height: h * 0.126,
          child: Opacity(
            opacity: _herida > 0 && (_herida * 10).floor().isEven ? 0.35 : 1,
            child: DecoratedBox(
              // Con la estrella, brilla.
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: _estrella > 0
                    ? [
                        BoxShadow(
                          color: const Color(0xAAFFE082),
                          blurRadius: 18 + 6 * math.sin(_reloj * 10),
                        ),
                      ]
                    : null,
              ),
              child: SideSheep(
                characterId: personaje,
                t: _reloj,
                pose: !_enPiso
                    ? SidePose.jump
                    : (_mover != 0 ? SidePose.run : SidePose.idle),
                faceRight: _mira > 0,
                happy: _estrella > 0,
              ),
            ),
          ),
        ),
        _hud(),
        // Deja libre el sol o la luna (arriba a la derecha).
        Positioned(
          left: 8,
          width: w * _datos.f('minimapa_ancho', 0.45).clamp(0.2, 0.8),
          top: 44,
          child: _Minimapa(
            niveles: _datos.niveles.length,
            actual: _indice,
            avance: (_px / _metaX).clamp(0.0, 1.0),
            bandera: _banderaX / _metaX,
            pasoBandera: _pasoBandera,
          ),
        ),
        if (_avisoT > 0 && _avisoTexto != null)
          Positioned(
            left: 0,
            right: 0,
            top: h * 0.28,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xEEFFFBF0),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFF5D4037),
                    width: 2.5,
                  ),
                ),
                child: Text(
                  _avisoTexto!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF3E2723),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// El camino de la Biblia en una línea: los mundos de Génesis a Apocalipsis
/// (el actual resaltado) y, abajo, cuánto falta para la meta de este.
class _Minimapa extends StatelessWidget {
  const _Minimapa({
    required this.niveles,
    required this.actual,
    required this.avance,
    required this.bandera,
    required this.pasoBandera,
  });

  final int niveles, actual;
  final double avance, bandera;
  final bool pasoBandera;

  @override
  Widget build(BuildContext context) => Container(
    height: 40,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xCCFFFBF0),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFF5D4037), width: 1.5),
    ),
    child: CustomPaint(
      painter: _MinimapaPintor(niveles, actual, avance, bandera, pasoBandera),
    ),
  );
}

class _MinimapaPintor extends CustomPainter {
  _MinimapaPintor(
    this.niveles,
    this.actual,
    this.avance,
    this.bandera,
    this.pasoBandera,
  );

  final int niveles, actual;
  final double avance, bandera;
  final bool pasoBandera;

  @override
  void paint(Canvas canvas, Size s) {
    const marron = Color(0xFF5D4037);
    // Arriba: los mundos.
    final y1 = s.height * 0.28;
    final linea = Paint()
      ..color = marron.withValues(alpha: 0.5)
      ..strokeWidth = 2;
    canvas.drawLine(Offset(4, y1), Offset(s.width - 4, y1), linea);
    for (var i = 0; i < niveles; i++) {
      final x = 4 + (s.width - 8) * i / math.max(1, niveles - 1);
      final hecho = i < actual;
      final este = i == actual;
      canvas.drawCircle(
        Offset(x, y1),
        este ? 5.5 : 3.2,
        Paint()
          ..color = este
              ? const Color(0xFFFFB300)
              : (hecho ? const Color(0xFF43A047) : const Color(0xFFBDB5A6)),
      );
      if (este) {
        canvas.drawCircle(
          Offset(x, y1),
          5.5,
          Paint()
            ..color = marron
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }
    // Abajo: este mundo, de la largada a la meta.
    final y2 = s.height * 0.8;
    canvas.drawLine(Offset(4, y2), Offset(s.width - 4, y2), linea);
    canvas.drawLine(
      Offset(4, y2),
      Offset(4 + (s.width - 8) * avance, y2),
      Paint()
        ..color = const Color(0xFF43A047)
        ..strokeWidth = 3,
    );
    final xb = 4 + (s.width - 8) * bandera.clamp(0.0, 1.0);
    canvas.drawLine(
      Offset(xb, y2 - 6),
      Offset(xb, y2 + 1),
      Paint()
        ..color = pasoBandera ? const Color(0xFF43A047) : marron
        ..strokeWidth = 1.5,
    );
    canvas.drawCircle(
      Offset(s.width - 4, y2),
      4,
      Paint()..color = const Color(0xFFE53935),
    );
    canvas.drawCircle(
      Offset(4 + (s.width - 8) * avance, y2),
      4.5,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      Offset(4 + (s.width - 8) * avance, y2),
      4.5,
      Paint()
        ..color = marron
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_MinimapaPintor old) =>
      old.avance != avance ||
      old.actual != actual ||
      old.pasoBandera != pasoBandera;
}
