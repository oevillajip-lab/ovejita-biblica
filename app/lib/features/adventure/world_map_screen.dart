import 'dart:async';
import 'dart:math' as math;

import '../../core/ui/game_image.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_dialog.dart';

import '../../core/app_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import '../../core/servidor/eventos.dart';
import '../../core/ui/globo_aviso.dart';
import 'adventure_map.dart';
import 'adventure_screen.dart';
import '../../core/guias/ayuda_al_entrar.dart';

part 'widgets/mapa.dart';
part 'widgets/ruta.dart';

/// Vista general del viaje: el mapa con un pin por lugar. Los lugares ya
/// hechos llevan ✓, el actual salta con tu ovejita encima, los que faltan
/// tienen candado. Por donde ya pasaste queda una línea de puntitos (sin
/// repetir caminos) y una línea animada lleva al próximo lugar. El viaje es
/// en orden: no se puede ir a un lugar bloqueado.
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
            zonas: [map.zones[i].id],
            camino: map.zones[i].pin!.camino,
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
            zonas: r.zoneIds,
            camino: r.camino,
          );
        }(),
    ];
    places.sort((a, b) => a.first.compareTo(b.first));
    return places;
  }

  /// Un lugar se descubre al completar la zona que lo cuenta.
  bool _descubierto(AdventureMap map, MapLugar l, int done) {
    final z = l.zona == null ? -1 : map.zoneIndex(l.zona!);
    if (z < 0) return true;
    return done >= map.firstStopIndex(z) + map.zones[z].stops.length;
  }

  void _verLugar(AdventureMap map, MapLugar l, bool abierto) {
    final z = l.zona == null ? -1 : map.zoneIndex(l.zona!);
    final mensaje = abierto
        ? [
            if (l.texto.isNotEmpty) l.texto,
            if (l.cita.isNotEmpty) l.cita,
          ].join('\n\n')
        : 'Completa «${z >= 0 ? map.zones[z].name : 'el viaje'}» para '
              'descubrir lo que pasó en ${l.nombre}.';
    unawaited(
      showGameDialog(
        context,
        title: l.nombre,
        message: mensaje.isEmpty ? l.nombre : mensaje,
        picture: Icon(
          abierto ? Icons.place_rounded : Icons.lock_rounded,
          size: 56,
          color: abierto ? PlayfulColors.red : AppColors.textSecondary,
        ),
      ),
    );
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

  /// Abre acercado y con el lugar actual en el centro (como Logros).
  void _centerOn(Size screen, Size map, Offset pin, double zoom, double max) {
    if (_laidOut == screen) return;
    _laidOut = screen;
    final s = zoom.clamp(1.0, max).toDouble();
    final dx = (screen.width / 2 - pin.dx * s)
        .clamp(screen.width - map.width * s, 0.0)
        .toDouble();
    final dy = (screen.height / 2 - pin.dy * s)
        .clamp(math.min(screen.height - map.height * s, 0.0), 0.0)
        .toDouble();
    _view.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final prefs = state.preferences;
    return AyudaAlEntrar(
      clave: 'mapa',
      flotante: true,
      child: Scaffold(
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
            final ev = EventosServidor.instancia;
            return ListenableBuilder(
              listenable: Listenable.merge([prefs, ev]),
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
                          icon: Icons.arrow_back_rounded,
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
                              style: TextStyle(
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
                                view.zoom,
                                view.zoomMax,
                              );
                              return Stack(
                                children: [
                                  InteractiveViewer(
                                    transformationController: _view,
                                    constrained: false,
                                    minScale: 1,
                                    maxScale: view.zoomMax,
                                    child: SizedBox(
                                      width: w,
                                      height: h,
                                      child: Stack(
                                        children: [
                                          Positioned.fill(
                                            child: GameImage(
                                              view.image,
                                              fit: BoxFit.fill,
                                              filterQuality: FilterQuality.high,
                                            ),
                                          ),
                                          for (final i in view.iconos)
                                            Positioned(
                                              left: (i.x - i.ancho / 2) * w,
                                              top:
                                                  i.y * h -
                                                  i.alto * h * i.ancla,
                                              width: i.ancho * w,
                                              height: i.alto * h,
                                              child: IgnorePointer(
                                                child: GameImage(
                                                  i.imagen,
                                                  filterQuality:
                                                      FilterQuality.high,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Positioned.fill(
                                    child: AnimatedBuilder(
                                      animation: Listenable.merge([
                                        _view,
                                        _anim,
                                      ]),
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
                                        // Puntos de paso de cada lugar, en
                                        // pantalla.
                                        final caminos = [
                                          for (final p in places)
                                            [
                                              for (final c in p.camino)
                                                screen(c.$1, c.$2),
                                            ],
                                        ];
                                        // El rastro: solo hasta donde llegó.
                                        final rastro = tramosRecorridos(
                                          pts,
                                          caminos,
                                          currentPlace,
                                        );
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
                                                      child: _GeoLabel(
                                                        label: l,
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                            // Lugares de la Biblia: el nombre
                                            // siempre; lo que pasó ahí, al
                                            // completar su zona.
                                            for (final l in view.lugares)
                                              Builder(
                                                builder: (context) {
                                                  final p = screen(l.x, l.y);
                                                  final abierto = _descubierto(
                                                    map,
                                                    l,
                                                    done,
                                                  );
                                                  return Positioned(
                                                    left: p.dx - 70,
                                                    top: p.dy - 9,
                                                    width: 140,
                                                    child: _LugarBiblico(
                                                      lugar: l,
                                                      abierto: abierto,
                                                      onTap: () => _verLugar(
                                                        map,
                                                        l,
                                                        abierto,
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                            if (rastro.isNotEmpty)
                                              Positioned.fill(
                                                child: IgnorePointer(
                                                  child: CustomPaint(
                                                    painter: _RastroPainter(
                                                      rastro,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            if (hasNext)
                                              Positioned.fill(
                                                child: IgnorePointer(
                                                  child: CustomPaint(
                                                    painter: _NextLinePainter(
                                                      puntos: [
                                                        pts[currentPlace],
                                                        ...caminos[currentPlace +
                                                            1],
                                                        pts[currentPlace + 1],
                                                      ],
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
                                              if (currentPlace >= 0)
                                                currentPlace,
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
                                                secreta: places[i].tieneMision(
                                                  ev,
                                                ),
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
      ),
    );
  }
}
