// Mapa: lugares, carteles, pines de zona y dibujos.
part of '../world_map_screen.dart';

/// Un lugar del mapa: una zona o una región que abre un mapa ampliado.
class _Place {
  const _Place({
    required this.label,
    required this.x,
    required this.y,
    required this.side,
    required this.first,
    required this.last,
    required this.ready,
    this.zone,
    this.opens,
    this.zonas = const [],
    this.camino = const [],
  });

  /// Puntos de paso del camino que llega a este lugar.
  final List<(double, double)> camino;

  /// Ids de las zonas de este lugar (una, o las de la región).
  final List<String> zonas;

  /// Alguna de sus zonas tiene una misión secreta activa.
  bool tieneMision(EventosServidor ev) =>
      ev.misiones.any((m) => zonas.contains(m.zona));

  final String label;
  final double x;
  final double y;
  final String side;

  /// Primera y última zona (índices) que abarca este lugar.
  final int first;
  final int last;
  final bool ready;

  /// Zona a la que entra (si es una zona).
  final int? zone;

  /// Mapa ampliado que abre (si es una región).
  final String? opens;
}

/// Línea punteada animada desde el lugar actual hasta el próximo.
class _NextLinePainter extends CustomPainter {
  _NextLinePainter({required this.puntos, required this.phase});

  /// Del lugar actual al próximo, con sus puntos de paso.
  final List<Offset> puntos;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final path = caminoSuave(puntos);
    final outline = Paint()
      ..color = PlayfulColors.outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    final dash = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (final m in path.computeMetrics()) {
      const len = 12.0;
      const gap = 10.0;
      var dist = (phase * (len + gap)) % (len + gap) - (len + gap);
      while (dist < m.length) {
        final a = math.max(0.0, dist);
        final b = math.min(m.length, dist + len);
        if (b > a) {
          final seg = m.extractPath(a, b);
          canvas.drawPath(seg, outline);
          canvas.drawPath(seg, dash);
        }
        dist += len + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_NextLinePainter old) =>
      old.phase != phase || !_mismos(old.puntos, puntos);
}

class _GeoLabel extends StatelessWidget {
  const _GeoLabel({required this.label});

  final MapLabel label;

  @override
  Widget build(BuildContext context) {
    // Agua: azul oscuro en cursiva sobre el mar claro. Tierra: marrón oscuro
    // con un halo claro para que se lea sobre cualquier color.
    final color = label.water
        ? const Color(0xFF1C4E7A)
        : const Color(0xFF4A3220);
    return Text(
      label.water ? label.text : label.text.toUpperCase(),
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: label.water ? 15 : 14,
        fontWeight: FontWeight.w700,
        fontStyle: label.water ? FontStyle.italic : FontStyle.normal,
        letterSpacing: label.water ? 0.5 : 2,
        color: color,
        shadows: const [
          Shadow(color: Color(0xCCFFFFFF), blurRadius: 4),
          Shadow(color: Color(0xCCFFFFFF), blurRadius: 2),
        ],
      ),
    );
  }
}

/// Un lugar de la Biblia en el mapa: un puntito con su nombre. Bloqueado se
/// ve gris con un candado chico.
class _LugarBiblico extends StatelessWidget {
  const _LugarBiblico({
    required this.lugar,
    required this.abierto,
    required this.onTap,
  });

  final MapLugar lugar;
  final bool abierto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: abierto
        ? lugar.nombre
        : Interfaz.f('adventure.mapa.bloqueado', '{1} (bloqueado)', [
            lugar.nombre,
          ]),
    child: BotonServidor(
      id: 'adventure.mapa.toque_toque',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: abierto ? PlayfulColors.red : const Color(0xFFB8B2A6),
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
            const SizedBox(width: 3),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: abierto ? 0.9 : 0.7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!abierto) ...[
                      Icon(
                        Icons.lock_rounded,
                        size: 10,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 2),
                    ],
                    Flexible(
                      child: Text(
                        lugar.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: abierto
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

enum _PinStatus { done, current, locked, soon }

class _ZonePin extends StatelessWidget {
  const _ZonePin({
    this.showLabel = true,
    required this.label,
    required this.side,
    required this.number,
    required this.x,
    required this.y,
    required this.status,
    required this.anim,
    required this.avatar,
    required this.onTap,
    this.secreta = false,
  });

  /// Hay una misión secreta aquí: un «!» que salta.
  final bool secreta;
  final bool showLabel;
  final String label;
  final String side;
  final int number;
  final double x;
  final double y;
  final _PinStatus status;
  final Animation<double> anim;
  final Widget? avatar;
  final VoidCallback onTap;

  static const pinW = 34.0;
  static const pinH = 44.0;

  /// Tamaño de la ovejita sobre el mapa.
  static const ovejita = 66.0;

  /// Muy cerca del borde de arriba del mapa: la ovejita va debajo del punto.
  bool get avatarAbajo => y < 120;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      _PinStatus.done => PlayfulColors.green,
      _PinStatus.current => PlayfulColors.red,
      _PinStatus.locked => const Color(0xFFB8B2A6),
      _PinStatus.soon => const Color(0xFFD9D4CA),
    };
    final pin = CustomPaint(
      size: const Size(pinW, pinH),
      painter: _PinPainter(color),
      child: SizedBox(
        width: pinW,
        height: pinH * 0.78,
        child: Center(
          child: switch (status) {
            _PinStatus.done => const Icon(
              Icons.check_rounded,
              color: Colors.white,
              size: 22,
            ),
            _PinStatus.locked => const Icon(
              Icons.lock_rounded,
              color: Colors.white,
              size: 18,
            ),
            _PinStatus.soon => const Icon(
              Icons.schedule_rounded,
              color: Color(0xFF6F6A60),
              size: 18,
            ),
            _PinStatus.current => Text(
              '$number',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 17,
              ),
            ),
          },
        ),
      ),
    );
    final tag = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: PlayfulColors.outline, width: 1.8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: status == _PinStatus.soon || status == _PinStatus.locked
              ? AppColors.textSecondary
              : AppColors.textPrimary,
        ),
      ),
    );
    const labelW = 150.0;

    return Positioned(
      left: x - labelW - pinW / 2,
      top: y - pinH - 68,
      width: labelW * 2 + pinW,
      height: pinH + 68 + 30,
      child: AnimatedBuilder(
        animation: anim,
        builder: (context, child) {
          final bounce = status == _PinStatus.current || avatar != null
              ? -math.sin(anim.value * math.pi * 2).abs() * 8
              : 0.0;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              // Zona completada: queda pintada de color.
              if (status == _PinStatus.done || status == _PinStatus.current)
                Positioned(
                  left: labelW + pinW / 2 - 34,
                  top: 68 + pinH - 34,
                  child: IgnorePointer(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color:
                            (status == _PinStatus.done
                                    ? PlayfulColors.green
                                    : PlayfulColors.yellow)
                                .withValues(alpha: 0.45),
                        border: Border.all(
                          color: status == _PinStatus.done
                              ? PlayfulColors.green
                              : PlayfulColors.orange,
                          width: 3,
                        ),
                      ),
                    ),
                  ),
                ),
              // Pin con la punta justo sobre el lugar. En el lugar actual,
              // la ovejita misma hace de pin.
              if (avatar == null)
                Positioned(
                  left: labelW,
                  top: 68 + bounce,
                  child: Semantics(
                    button: true,
                    label: Interfaz.f('adventure.mapa.zona', 'Zona {1}: {2}', [
                      number,
                      label,
                    ]),
                    child: BotonServidor(
                      id: 'adventure.mapa.toque_toque_2',
                      child: GestureDetector(onTap: onTap, child: pin),
                    ),
                  ),
                )
              else if (avatarAbajo)
                // Lugar pegado al borde de arriba: la ovejita cuelga debajo
                // del punto, así no se corta ni hace falta dejar aire.
                Positioned(
                  left: labelW + pinW / 2 - ovejita / 2,
                  top: 68 + pinH - 2 - bounce,
                  child: Semantics(
                    button: true,
                    label: Interfaz.f(
                      'adventure.mapa.zona_estas_aqui',
                      'Zona {1}: {2} (estás aquí)',
                      [number, label],
                    ),
                    child: BotonServidor(
                      id: 'adventure.mapa.toque_toque_3',
                      child: GestureDetector(
                        onTap: onTap,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Transform.flip(
                              flipY: true,
                              child: CustomPaint(
                                size: const Size(18, 12),
                                painter: _PointerPainter(),
                              ),
                            ),
                            avatar!,
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              else
                Positioned(
                  left: labelW + pinW / 2 - ovejita / 2,
                  top: 68 + pinH - (ovejita + 12) + bounce,
                  child: Semantics(
                    button: true,
                    label: Interfaz.f(
                      'adventure.mapa.zona_estas_aqui_2',
                      'Zona {1}: {2} (estás aquí)',
                      [number, label],
                    ),
                    child: BotonServidor(
                      id: 'adventure.mapa.toque_toque_4',
                      child: GestureDetector(
                        onTap: onTap,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            avatar!,
                            CustomPaint(
                              size: const Size(18, 12),
                              painter: _PointerPainter(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (secreta)
                Positioned(
                  left: avatar == null
                      ? labelW + pinW - 10
                      : labelW + pinW / 2 + ovejita * 0.29,
                  top:
                      (avatar == null ? 68 - 18 : 68 + pinH - (ovejita + 20)) -
                      math.sin(anim.value * math.pi * 4).abs() * 10,
                  child: IgnorePointer(
                    child: GloboAviso(GloboAviso.alerta, alto: 26),
                  ),
                ),
              if (showLabel)
                Positioned(
                  left: avatar == null && side == 'left'
                      ? 0
                      : (avatar == null && side == 'right'
                            ? labelW + pinW + 4
                            : 0),
                  right: avatar == null && side == 'right'
                      ? 0
                      : (avatar == null && side == 'left'
                            ? labelW + pinW + 4
                            : 0),
                  top: avatar != null && avatarAbajo
                      ? 68 + pinH + 100
                      : avatar != null || side == 'bottom'
                      ? 68 + pinH + 2
                      : 68 + 12,
                  child: Align(
                    alignment: avatar == null && side == 'left'
                        ? Alignment.centerRight
                        : avatar == null && side == 'right'
                        ? Alignment.centerLeft
                        : Alignment.center,
                    child: BotonServidor(
                      id: 'adventure.mapa.toque_toque_5',
                      child: GestureDetector(onTap: onTap, child: tag),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// La ovejita llega caminando: arranca [desde] (de donde estaba, en puntos del
/// mapa, respecto de aquí) y se desliza hasta su lugar. Sin [desde], ya está.
class _Camina extends StatelessWidget {
  const _Camina({required this.desde, required this.child});

  final Offset? desde;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final inicio = desde;
    if (inicio == null) return child;
    return TweenAnimationBuilder<Offset>(
      tween: Tween(begin: inicio, end: Offset.zero),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeInOut,
      builder: (_, d, hijo) => Transform.translate(offset: d, child: hijo),
      child: child,
    );
  }
}

/// Puntita debajo de la ovejita que marca el lugar exacto.
class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = PlayfulColors.outline);
  }

  @override
  bool shouldRepaint(_PointerPainter old) => false;
}

class _PinPainter extends CustomPainter {
  _PinPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = w / 2 - 2;
    final c = Offset(w / 2, r + 2);
    final path = Path()
      ..moveTo(w / 2, h - 1)
      ..quadraticBezierTo(w * 0.12, h * 0.55, c.dx - r, c.dy)
      ..arcTo(Rect.fromCircle(center: c, radius: r), math.pi, math.pi, false)
      ..quadraticBezierTo(w * 0.88, h * 0.55, w / 2, h - 1)
      ..close();
    canvas.drawShadow(path, Colors.black, 3, false);
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = PlayfulColors.outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_PinPainter old) => old.color != color;
}
