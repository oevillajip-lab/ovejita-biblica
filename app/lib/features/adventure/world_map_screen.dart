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
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/ui/icono_juego.dart';

part 'widgets/mapa.dart';
part 'widgets/ruta.dart';
part 'widgets/lugares.dart';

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

  /// Lugar (ya pasado) al que el jugador llevó la ovejita; null = en el
  /// lugar actual. [_vinoDe] es de donde salió, para verla caminar.
  int? _ovejitaEn;
  int? _vinoDe;

  @override
  void dispose() {
    _anim.dispose();
    _view.dispose();
    super.dispose();
  }

  void _open(AdventureMap map, _Place p, int done, int i, int parada) {
    final current = map.currentZone(done);
    if (!p.ready) {
      _toast(
        Interfaz.f(
          'adventure.world_map_screen.muy_pronto',
          '{1}: ¡muy pronto!',
          [p.label],
        ),
      );
      return;
    }
    if (p.first > current) {
      _toast(
        Interfaz.f(
          'adventure.world_map_screen.primero_termina_el_viaje_sigue_en',
          'Primero termina {1}. El viaje sigue en orden.',
          [map.zones[current].name],
        ),
      );
      return;
    }
    // Un mundo ya pasado, con la ovejita en otro lado: ella camina hasta ahí.
    // (Tocar de nuevo, o el lugar actual, abre.)
    if (p.last < current && i != parada) {
      setState(() {
        _vinoDe = parada;
        _ovejitaEn = i;
      });
      return;
    }
    // Al abrir, la ovejita queda quieta (y si es el lugar actual, vuelve).
    if (_vinoDe != null || (p.last >= current && _ovejitaEn != null)) {
      setState(() {
        _vinoDe = null;
        if (p.last >= current) _ovejitaEn = null;
      });
    }
    if (p.opens != null) {
      Navigator.of(context).push(
        RutaServidor<void>(builder: (_) => WorldMapScreen(mapId: p.opens!)),
      );
    } else {
      Navigator.of(context).push(
        RutaServidor<void>(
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
                // Donde está parada la ovejita: en el lugar actual, o en un
                // mundo ya pasado al que la llevó el jugador.
                final llevada = _ovejitaEn;
                final parada =
                    llevada != null &&
                        llevada < places.length &&
                        places[llevada].last < current
                    ? llevada
                    : currentPlace;
                final topBar = SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                    child: Row(
                      children: [
                        RoundIconButton(
                          icon: Icons.arrow_back_rounded,
                          color: PlayfulColors.orange,
                          tooltip: Interfaz.t(
                            'adventure.world_map_screen.atras',
                            'Atrás',
                          ),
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
                              Interfaz.f(
                                'adventure.world_map_screen.zona',
                                'Zona {1}: {2}',
                                [current + 1, map.zones[current].name],
                              ),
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
                                                    // El centro del puntito
                                                    // (12 px) cae en el lugar.
                                                    left: p.dx - 6,
                                                    top: p.dy - 9,
                                                    width: 160,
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
                                                if (k != parada) k,
                                              if (parada >= 0) parada,
                                            ])
                                              _ZonePin(
                                                // Si queda tapado por la
                                                // ovejita, sin cartel.
                                                showLabel:
                                                    i == parada ||
                                                    parada < 0 ||
                                                    (pts[i] - pts[parada])
                                                            .distance >
                                                        75,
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
                                                avatar: i == parada
                                                    ? _Camina(
                                                        desde:
                                                            _vinoDe != null &&
                                                                _vinoDe! >= 0 &&
                                                                _vinoDe != i
                                                            ? pts[_vinoDe!] -
                                                                  pts[i]
                                                            : null,
                                                        child: PlayerAvatar(
                                                          characterId:
                                                              state
                                                                  .mascot
                                                                  ?.characterId ??
                                                              'ovejita',
                                                          colorId: state
                                                              .profile
                                                              ?.avatarColor,
                                                          size:
                                                              _ZonePin.ovejita,
                                                        ),
                                                      )
                                                    : null,
                                                secreta: places[i].tieneMision(
                                                  ev,
                                                ),
                                                onTap: () => _open(
                                                  map,
                                                  places[i],
                                                  done,
                                                  i,
                                                  parada,
                                                ),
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
                          Interfaz.t(
                            'adventure.world_map_screen.mueve_el_mapa_con_el_dedo_to',
                            'Mueve el mapa con el dedo · toca un lugar para entrar',
                          ),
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
