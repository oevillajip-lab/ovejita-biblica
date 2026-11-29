import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import 'adventure_map.dart';
import 'adventure_screen.dart';

/// Mapa general de la Biblia: todas las zonas con su pin, su nombre y la
/// línea del recorrido (lo hecho en color, lo que falta punteado). Tocando
/// una zona se entra a su camino de paradas.
class WorldMapScreen extends StatefulWidget {
  const WorldMapScreen({super.key});

  @override
  State<WorldMapScreen> createState() => _WorldMapScreenState();
}

class _WorldMapScreenState extends State<WorldMapScreen>
    with SingleTickerProviderStateMixin {
  late final Future<AdventureMap> _map = AdventureMap.load();
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat();
  final _view = TransformationController();
  Size? _laidOut;

  @override
  void dispose() {
    _anim.dispose();
    _view.dispose();
    super.dispose();
  }

  void _openZone(AdventureMap map, int zone, int done) {
    final z = map.zones[zone];
    if (!z.ready) {
      _toast('${z.name}: ¡muy pronto!');
      return;
    }
    if (done < map.firstStopIndex(zone)) {
      _toast(
        'Termina ${map.zones[map.currentZone(done)].name} para llegar aquí.',
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdventureScreen(initialZone: zone),
      ),
    );
  }

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  /// Al abrir, centra la vista en la zona actual.
  void _centerOn(Size screen, Size map, Offset pin) {
    if (_laidOut == screen) return;
    _laidOut = screen;
    final dx = (screen.width / 2 - pin.dx).clamp(screen.width - map.width, 0.0);
    _view.value = Matrix4.identity()..translateByDouble(dx, 0, 0, 1);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final prefs = state.preferences;
    return Scaffold(
      backgroundColor: const Color(0xFFBFE3F2),
      body: FutureBuilder<AdventureMap>(
        future: _map,
        builder: (context, snap) {
          final map = snap.data;
          final overview = map?.overview;
          if (map == null || overview == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListenableBuilder(
            listenable: prefs,
            builder: (context, _) {
              final done = prefs.mapStopsDone;
              final current = map.currentZone(done);
              return LayoutBuilder(
                builder: (context, box) {
                  // El mapa ocupa todo el alto; si es más ancho, se mueve de costado.
                  final h = box.maxHeight;
                  final w = math.max(
                    box.maxWidth,
                    h * overview.width / overview.height,
                  );
                  final mapSize = Size(w, h);
                  Offset local(double x, double y) => Offset(x * w, y * h);
                  final cur = map.zones[current].pin!;
                  _centerOn(box.biggest, mapSize, local(cur.x, cur.y));
                  return Stack(
                    children: [
                      InteractiveViewer(
                        transformationController: _view,
                        constrained: false,
                        minScale: 1,
                        maxScale: 4,
                        child: SizedBox(
                          width: w,
                          height: h,
                          child: Image.asset(overview.image, fit: BoxFit.fill),
                        ),
                      ),
                      // Todo lo de encima (rótulos, recorrido, pines) mantiene su
                      // tamaño al hacer zoom, como en un mapa de verdad.
                      Positioned.fill(
                        child: AnimatedBuilder(
                          animation: Listenable.merge([_view, _anim]),
                          builder: (context, _) {
                            final m = _view.value;
                            Offset screen(double x, double y) =>
                                MatrixUtils.transformPoint(m, local(x, y));
                            final pins = [
                              for (final z in map.zones)
                                screen(z.pin!.x, z.pin!.y),
                            ];
                            final scale = m.getMaxScaleOnAxis();
                            bool crowded(int i) {
                              for (var j = 0; j < pins.length; j++) {
                                if (j != i &&
                                    (pins[j] - pins[i]).distance < 70) {
                                  return true;
                                }
                              }
                              return false;
                            }

                            return Stack(
                              clipBehavior: Clip.hardEdge,
                              children: [
                                for (final l in overview.labels)
                                  Builder(
                                    builder: (context) {
                                      final p = screen(l.x, l.y);
                                      return Positioned(
                                        left: p.dx - 80,
                                        top: p.dy - 12,
                                        width: 160,
                                        child: IgnorePointer(
                                          child: _GeoLabel(label: l),
                                        ),
                                      );
                                    },
                                  ),
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: CustomPaint(
                                      painter: _RoutePainter(
                                        points: pins,
                                        reached: current,
                                        phase: _anim.value,
                                      ),
                                    ),
                                  ),
                                ),
                                for (var i = 0; i < map.zones.length; i++)
                                  _ZonePin(
                                    zone: map.zones[i],
                                    number: i + 1,
                                    x: pins[i].dx,
                                    y: pins[i].dy,
                                    // Con los pines muy juntos, el nombre aparece al acercar.
                                    showLabel:
                                        i == current ||
                                        scale >= 2.2 ||
                                        !crowded(i),
                                    status: !map.zones[i].ready
                                        ? _PinStatus.soon
                                        : i < current
                                        ? _PinStatus.done
                                        : i == current
                                        ? _PinStatus.current
                                        : _PinStatus.locked,
                                    anim: _anim,
                                    avatar: i == current
                                        ? PlayerAvatar(
                                            characterId:
                                                state.mascot?.characterId ??
                                                'ovejita',
                                            colorId: state.profile?.avatarColor,
                                            size: 40,
                                          )
                                        : null,
                                    onTap: () => _openZone(map, i, done),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                      SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                          child: Row(
                            children: [
                              RoundIconButton(
                                icon: Icons.arrow_back_rounded,
                                color: PlayfulColors.orange,
                                tooltip: 'Atrás',
                                onPressed: () =>
                                    Navigator.of(context).maybePop(),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: PlayfulColors.outline,
                                      width: 2.5,
                                    ),
                                  ),
                                  child: Text(
                                    'Zona ${current + 1}: ${map.zones[current].name}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 16,
                        child: SafeArea(
                          top: false,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xE6FFFFFF),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Text(
                                'Pellizca para acercar · toca una zona para entrar',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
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

/// Línea del recorrido entre zonas, con curvas suaves. Lo recorrido va en
/// color y grueso; lo que falta, punteado blanco. El tramo siguiente tiene
/// puntitos que avanzan.
class _RoutePainter extends CustomPainter {
  _RoutePainter({
    required this.points,
    required this.reached,
    required this.phase,
  });

  final List<Offset> points;
  final int reached;
  final double phase;

  Path _segment(Offset a, Offset b, int i) {
    final mid = Offset.lerp(a, b, 0.5)!;
    final d = b - a;
    final normal = Offset(-d.dy, d.dx) / (d.distance == 0 ? 1 : d.distance);
    final ctrl = mid + normal * d.distance * 0.18 * (i.isEven ? 1 : -1);
    return Path()
      ..moveTo(a.dx, a.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy, b.dx, b.dy);
  }

  void _dashed(
    Canvas canvas,
    Path path,
    Paint paint,
    double dash,
    double gap,
    double offset,
  ) {
    for (final m in path.computeMetrics()) {
      var dist = -offset % (dash + gap);
      while (dist < m.length) {
        final start = math.max(0.0, dist);
        final end = math.min(m.length, dist + dash);
        if (end > start) canvas.drawPath(m.extractPath(start, end), paint);
        dist += dash + gap;
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < points.length - 1; i++) {
      final path = _segment(points[i], points[i + 1], i);
      if (i < reached) {
        canvas.drawPath(
          path,
          Paint()
            ..color = PlayfulColors.outline
            ..style = PaintingStyle.stroke
            ..strokeWidth = 8
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawPath(
          path,
          Paint()
            ..color = const Color(0xFFFF9F43)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round,
        );
      } else {
        final next = i == reached;
        _dashed(
          canvas,
          path,
          Paint()
            ..color = next ? Colors.white : const Color(0xCCFFFFFF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = next ? 5 : 3.5
            ..strokeCap = StrokeCap.round,
          next ? 10 : 7,
          next ? 9 : 8,
          next ? -phase * 19 : 0,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.phase != phase || old.reached != reached || old.points != points;
}

enum _PinStatus { done, current, locked, soon }

class _ZonePin extends StatelessWidget {
  const _ZonePin({
    required this.zone,
    required this.number,
    required this.x,
    required this.y,
    required this.status,
    required this.anim,
    required this.avatar,
    required this.onTap,
    this.showLabel = true,
  });

  final bool showLabel;
  final MapZone zone;
  final int number;
  final double x;
  final double y;
  final _PinStatus status;
  final Animation<double> anim;
  final Widget? avatar;
  final VoidCallback onTap;

  static const pinW = 34.0;
  static const pinH = 44.0;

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
    final label = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: PlayfulColors.outline, width: 1.8),
      ),
      child: Text(
        zone.pin!.label,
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
    final side = zone.pin!.side;
    return Positioned(
      left: x - labelW - pinW / 2,
      top: y - pinH - 46,
      width: labelW * 2 + pinW,
      height: pinH + 46 + 30,
      child: AnimatedBuilder(
        animation: anim,
        builder: (context, child) {
          final bounce = status == _PinStatus.current
              ? -math.sin(anim.value * math.pi * 2).abs() * 8
              : 0.0;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              // Pin con la punta justo sobre el lugar.
              Positioned(
                left: labelW,
                top: 46 + bounce,
                child: Semantics(
                  button: true,
                  label: 'Zona $number: ${zone.name}',
                  child: GestureDetector(onTap: onTap, child: pin),
                ),
              ),
              if (avatar != null)
                Positioned(
                  left: labelW,
                  top: bounce,
                  child: IgnorePointer(child: avatar!),
                ),
              if (showLabel)
                Positioned(
                  left: side == 'left'
                      ? 0
                      : (side == 'right' ? labelW + pinW + 4 : 0),
                  right: side == 'right'
                      ? 0
                      : (side == 'left' ? labelW + pinW + 4 : 0),
                  top: side == 'bottom' ? 46 + pinH + 2 : 46 + 12,
                  child: Align(
                    alignment: side == 'left'
                        ? Alignment.centerRight
                        : side == 'right'
                        ? Alignment.centerLeft
                        : Alignment.center,
                    child: GestureDetector(onTap: onTap, child: label),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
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
