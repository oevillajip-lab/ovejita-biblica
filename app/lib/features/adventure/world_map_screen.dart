import 'dart:math' as math;

import '../../core/ui/game_image.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_dialog.dart';

import '../../core/app_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import 'adventure_map.dart';
import 'adventure_screen.dart';
import '../../core/ui/glifo.dart';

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
  });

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

/// Vista general del viaje: el mapa con un pin por lugar. Los lugares ya
/// hechos llevan ✓, el actual salta con tu ovejita encima, los que faltan
/// tienen candado. Solo se dibuja la línea hasta el próximo lugar. El viaje
/// es en orden: no se puede ir a un lugar bloqueado.
class WorldMapScreen extends StatefulWidget {
  const WorldMapScreen({super.key, this.mapId = 'general'});

  /// 'general' o un mapa ampliado como 'canaan'.
  final String mapId;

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

  List<_Place> _places(AdventureMap map, MapOverview view) {
    final places = <_Place>[
      for (var i = 0; i < map.zones.length; i++)
        if (map.zones[i].pin?.map == widget.mapId)
          _Place(
            label: map.zones[i].pin!.label,
            x: map.zones[i].pin!.x,
            y: map.zones[i].pin!.y,
            side: map.zones[i].pin!.side,
            first: i,
            last: i,
            ready: map.zones[i].ready,
            zone: i,
          ),
      for (final r in view.regions)
        () {
          final idx = r.zoneIds.map(map.zoneIndex).where((i) => i >= 0).toList()
            ..sort();
          return _Place(
            label: r.label,
            x: r.x,
            y: r.y,
            side: r.side,
            first: idx.first,
            last: idx.last,
            ready: true,
            opens: r.opens,
          );
        }(),
    ];
    places.sort((a, b) => a.first.compareTo(b.first));
    return places;
  }

  void _open(AdventureMap map, _Place p, int done) {
    final current = map.currentZone(done);
    if (!p.ready) {
      _toast('${p.label}: ¡muy pronto!');
      return;
    }
    if (p.first > current) {
      _toast(
        'Primero termina ${map.zones[current].name}. El viaje sigue en orden.',
      );
      return;
    }
    if (p.opens != null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => WorldMapScreen(mapId: p.opens!),
        ),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AdventureScreen(initialZone: p.zone),
        ),
      );
    }
  }

  void _toast(String msg) => showGameToast(context, msg);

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
      backgroundColor: const Color(0xFF1F5E96),
      body: FutureBuilder<AdventureMap>(
        future: _map,
        initialData: AdventureMap.cached,
        builder: (context, snap) {
          final map = snap.data;
          final view = map?.maps[widget.mapId];
          if (map == null || view == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final places = _places(map, view);
          return ListenableBuilder(
            listenable: prefs,
            builder: (context, _) {
              final done = prefs.mapStopsDone;
              final current = map.currentZone(done);
              final currentPlace = places.indexWhere(
                (p) => p.first <= current && current <= p.last,
              );
              final topBar = SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                  child: Row(
                    children: [
                      RoundIconButton(
                        icon: Glifo.atras,
                        color: PlayfulColors.orange,
                        tooltip: 'Atrás',
                        onPressed: () => Navigator.of(context).maybePop(),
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
              );
              return SafeArea(
                child: Column(
                  children: [
                    topBar,
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2F7FC1),
                          borderRadius: BorderRadius.circular(26),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x40000000),
                              blurRadius: 10,
                              offset: Offset(0, 5),
                            ),
                          ],
                        ),
                        // El borde va encima del mapa, así las esquinas
                        // quedan limpias.
                        foregroundDecoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                            color: PlayfulColors.outline,
                            width: 4,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final h = box.maxHeight;
                            final w = math.max(
                              box.maxWidth,
                              h * view.width / view.height,
                            );
                            Offset local(double x, double y) =>
                                Offset(x * w, y * h);
                            final focus = currentPlace >= 0
                                ? places[currentPlace]
                                : places.first;
                            _centerOn(
                              box.biggest,
                              Size(w, h),
                              local(focus.x, focus.y),
                            );
                            return Stack(
                              children: [
                                InteractiveViewer(
                                  transformationController: _view,
                                  constrained: false,
                                  minScale: 1,
                                  maxScale: 1.6,
                                  child: SizedBox(
                                    width: w,
                                    height: h,
                                    child: GameImage(
                                      view.image,
                                      fit: BoxFit.fill,
                                      filterQuality: FilterQuality.high,
                                    ),
                                  ),
                                ),
                                Positioned.fill(
                                  child: AnimatedBuilder(
                                    animation: Listenable.merge([_view, _anim]),
                                    builder: (context, _) {
                                      final m = _view.value;
                                      Offset screen(double x, double y) =>
                                          MatrixUtils.transformPoint(
                                            m,
                                            local(x, y),
                                          );
                                      final pts = [
                                        for (final p in places)
                                          screen(p.x, p.y),
                                      ];
                                      // Solo la línea al próximo lugar.
                                      final hasNext =
                                          currentPlace >= 0 &&
                                          currentPlace + 1 < places.length;
                                      return Stack(
                                        clipBehavior: Clip.hardEdge,
                                        children: [
                                          for (final l in view.labels)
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
                                          if (hasNext)
                                            Positioned.fill(
                                              child: IgnorePointer(
                                                child: CustomPaint(
                                                  painter: _NextLinePainter(
                                                    from: pts[currentPlace],
                                                    to: pts[currentPlace + 1],
                                                    phase: _anim.value,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          // El lugar actual se dibuja último,
                                          // encima de los demás.
                                          for (final i in [
                                            for (
                                              var k = 0;
                                              k < places.length;
                                              k++
                                            )
                                              if (k != currentPlace) k,
                                            if (currentPlace >= 0) currentPlace,
                                          ])
                                            _ZonePin(
                                              // Si queda tapado por la
                                              // ovejita, sin cartel.
                                              showLabel:
                                                  i == currentPlace ||
                                                  currentPlace < 0 ||
                                                  (pts[i] - pts[currentPlace])
                                                          .distance >
                                                      90,
                                              label: places[i].label,
                                              side: places[i].side,
                                              number: places[i].first + 1,
                                              x: pts[i].dx,
                                              y: pts[i].dy,
                                              status: !places[i].ready
                                                  ? _PinStatus.soon
                                                  : places[i].last < current
                                                  ? _PinStatus.done
                                                  : i == currentPlace
                                                  ? _PinStatus.current
                                                  : _PinStatus.locked,
                                              anim: _anim,
                                              avatar: i == currentPlace
                                                  ? PlayerAvatar(
                                                      characterId:
                                                          state
                                                              .mascot
                                                              ?.characterId ??
                                                          'ovejita',
                                                      colorId: state
                                                          .profile
                                                          ?.avatarColor,
                                                      size: 84,
                                                    )
                                                  : null,
                                              onTap: () =>
                                                  _open(map, places[i], done),
                                            ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Text(
                        'Mueve el mapa con el dedo · toca un lugar para entrar',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.95),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Línea punteada animada desde el lugar actual hasta el próximo.
class _NextLinePainter extends CustomPainter {
  _NextLinePainter({required this.from, required this.to, required this.phase});

  final Offset from;
  final Offset to;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final d = to - from;
    final normal = Offset(-d.dy, d.dx) / (d.distance == 0 ? 1 : d.distance);
    final ctrl = Offset.lerp(from, to, 0.5)! + normal * d.distance * 0.15;
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy, to.dx, to.dy);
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
      old.phase != phase || old.from != from || old.to != to;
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
  });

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
            _PinStatus.done => const GlifoIcon(
              Glifo.listo,
              color: Colors.white,
              size: 22,
            ),
            _PinStatus.locked => const GlifoIcon(
              Glifo.candado,
              color: Colors.white,
              size: 18,
            ),
            _PinStatus.soon => const GlifoIcon(
              Glifo.reloj,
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
          final bounce = status == _PinStatus.current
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
                    label: 'Zona $number: $label',
                    child: GestureDetector(onTap: onTap, child: pin),
                  ),
                )
              else
                Positioned(
                  left: labelW + pinW / 2 - 42,
                  top: 68 + pinH - 96 + bounce,
                  child: Semantics(
                    button: true,
                    label: 'Zona $number: $label (estás aquí)',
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
                  top: avatar != null || side == 'bottom'
                      ? 68 + pinH + 2
                      : 68 + 12,
                  child: Align(
                    alignment: avatar == null && side == 'left'
                        ? Alignment.centerRight
                        : avatar == null && side == 'right'
                        ? Alignment.centerLeft
                        : Alignment.center,
                    child: GestureDetector(onTap: onTap, child: tag),
                  ),
                ),
            ],
          );
        },
      ),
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
