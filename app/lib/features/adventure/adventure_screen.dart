import 'dart:math' as math;

import '../../core/ui/game_image.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_dialog.dart';

import '../../core/app_scope.dart';
import '../../core/ui/economy_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import '../stop_games/stop_game_screen.dart';
import '../../core/servidor/eventos.dart';
import '../../core/ui/globo_aviso.dart';
import 'adventure_map.dart';
import 'camino_zona.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/app_state.dart';
import '../../core/offline/preguntas_guardadas.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';

part 'widgets/paradas.dart';

/// Modo aventura: el mapa de la Biblia. Se empieza abajo (Génesis) y se sube
/// zona por zona. Cada parada es una historia; al completarla se abre la
/// siguiente.
class AdventureScreen extends StatefulWidget {
  const AdventureScreen({super.key, this.initialZone});

  /// Zona a mostrar al abrir (si no, la parada actual).
  final int? initialZone;

  @override
  State<AdventureScreen> createState() => _AdventureScreenState();
}

class _AdventureScreenState extends State<AdventureScreen>
    with SingleTickerProviderStateMixin {
  late final Future<AdventureMap> _map = AdventureMap.load();
  final _scroll = ScrollController();
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);
  bool _scrolled = false;

  static const _bannerHeight = 92.0;

  @override
  void dispose() {
    _scroll.dispose();
    _bob.dispose();
    super.dispose();
  }

  /// Lleva la vista hasta la parada actual.
  void _scrollToCurrent(AdventureMap map, int done, double width) {
    if (_scrolled) return;
    _scrolled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      var offset = 0.0;
      var remaining = done;
      final target = widget.initialZone;
      if (target != null && target != map.currentZone(done)) {
        for (var i = 0; i < target; i++) {
          final z = map.zones[i];
          offset +=
              _bannerHeight + (z.ready ? width * z.height / z.width : 160.0);
        }
        _scroll.jumpTo(math.min(offset, _scroll.position.maxScrollExtent));
        return;
      }
      for (final z in map.zones) {
        final h = z.ready ? width * z.height / z.width : 160.0;
        offset += _bannerHeight;
        if (remaining < z.stops.length) {
          final stop = z.stops[remaining];
          offset += (1 - stop.y) * h;
          break;
        }
        remaining -= z.stops.length;
        offset += h;
      }
      final view = _scroll.position.viewportDimension;
      _scroll.jumpTo(
        math.max(
          0,
          math.min(offset - view * 0.4, _scroll.position.maxScrollExtent),
        ),
      );
    });
  }

  /// Pregunta si quiere abrir la zona con Talentos y la abre.
  Future<bool> _askUnlock(MapZone zone) async {
    final app = AppScope.of(context);
    // Abrir una zona se cobra en el servidor: sin conexión, solo el aviso.
    if (app.offline) {
      await mostrarAvisoConexion(
        context,
        mensaje: Interfaz.t(
          'adventure.adventure_screen.abrir_una_zona_nueva_necesit',
          'Abrir una zona nueva necesita internet. Mientras tanto puedes seguir jugando lo que ya tienes abierto.',
        ),
      );
      return false;
    }
    final coins = app.config.economy.coins;
    final enough = app.talentos >= 5;
    final ok = await showGameDialog(
      context,
      picture: const TalentoIcon(size: 64),
      title: Interfaz.f('adventure.adventure_screen.abrir', 'Abrir «{1}»', [
        zone.name,
      ]),
      message: enough
          ? Interfaz.f(
              'adventure.adventure_screen.para_seguir_el_viaje_se_usan',
              'Para seguir el viaje se usan 5 {1}. Tienes {2}.',
              [coins, app.talentos],
            )
          : Interfaz.f(
              'adventure.adventure_screen.para_seguir_el_viaje_necesitas_5',
              'Para seguir el viaje necesitas 5 {1} y tienes {2}. Gánalos completando paradas y misiones.',
              [coins, app.talentos],
            ),
      confirmLabel: enough
          ? Interfaz.f(
              'adventure.adventure_screen.abrir_por_5',
              'Abrir por 5 {1}',
              [coins],
            )
          : Interfaz.t('adventure.adventure_screen.entendido', 'Entendido'),
      cancelLabel: enough
          ? Interfaz.t('adventure.adventure_screen.ahora_no', 'Ahora no')
          : null,
    );
    if (!enough) return false;
    if (ok != true || !mounted) return false;
    final error = await app.unlockZone();
    if (!mounted) return false;
    showGameToast(
      context,
      error ??
          Interfaz.t(
            'adventure.adventure_screen.zona_abierta_el_viaje_sigue',
            '¡Zona abierta! El viaje sigue.',
          ),
    );
    return error == null;
  }

  Future<void> _openStop(AdventureMap map, int zoneIndex, int stopIndex) async {
    final app = AppScope.of(context);
    final prefs = app.preferences;
    final global = map.firstStopIndex(zoneIndex) + stopIndex;
    if (global <= prefs.mapStopsDone && zoneIndex >= app.zonesUnlocked) {
      if (!await _askUnlock(map.zones[zoneIndex])) return;
      if (!mounted) return;
    }
    if (global > prefs.mapStopsDone) {
      showGameToast(
        context,
        Interfaz.t(
          'adventure.adventure_screen.completa_la_parada_anterior',
          'Completa la parada anterior para abrir esta.',
        ),
      );
      return;
    }
    // Nada a medias: la parada se abre con el mapa de su mundo en el
    // teléfono; sin conexión y sin descargar, avisa que hace falta internet.
    if (!await asegurarRecursos(
          context,
          claves: [?map.zones[zoneIndex].imagenFondo],
          mensaje: _faltaMundo(),
        ) ||
        !mounted) {
      return;
    }
    await Navigator.of(context).push(
      RutaServidor<void>(
        builder: (_) => StopGameScreen(
          zone: map.zones[zoneIndex],
          zoneNumber: zoneIndex + 1,
          stopIndex: stopIndex,
          globalIndex: global,
        ),
      ),
    );
  }

  /// Misión secreta: se juega como una parada (sin gastar Lámpara) cuando
  /// el viaje ya llegó a esa zona.
  Future<void> _openMision(
    AdventureMap map,
    int zoneIndex,
    MisionSecreta m,
  ) async {
    final app = AppScope.of(context);
    final zone = map.zones[zoneIndex];
    final first = map.firstStopIndex(zoneIndex);
    if (app.preferences.mapStopsDone < first ||
        zoneIndex >= app.zonesUnlocked) {
      showGameToast(
        context,
        Interfaz.f(
          'adventure.adventure_screen.mision_secreta_llega_hasta_para_jugarla',
          '¡Misión secreta! Llega hasta {1} para jugarla.',
          [zone.name],
        ),
      );
      return;
    }
    if (!await asegurarRecursos(
          context,
          claves: [?zone.imagenFondo],
          mensaje: _faltaMundo(),
        ) ||
        !mounted) {
      return;
    }
    final parada = m.parada.clamp(0, zone.stops.length - 1);
    await Navigator.of(context).push(
      RutaServidor<void>(
        builder: (_) => StopGameScreen(
          zone: zone,
          zoneNumber: zoneIndex + 1,
          stopIndex: parada,
          globalIndex: first + parada,
          secreta: m,
        ),
      ),
    );
  }

  /// Llegó a un mundo que todavía no se bajó y no hay internet.
  String _faltaMundo() => Interfaz.t(
    'adventure.adventure_screen.falta_mundo',
    'Para seguir avanzando tienes que conectarte a internet: así se descarga el próximo mundo.',
  );

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final prefs = state.preferences;
    return Scaffold(
      backgroundColor: const Color(0xFF8DC85A),
      body: FutureBuilder<AdventureMap>(
        future: _map,
        initialData: AdventureMap.cached,
        builder: (context, snap) {
          final map = snap.data;
          if (map == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListenableBuilder(
            listenable: Listenable.merge([prefs, EventosServidor.instancia]),
            builder: (context, _) {
              final done = prefs.mapStopsDone;
              return Stack(
                children: [
                  LayoutBuilder(
                    builder: (context, box) {
                      _scrollToCurrent(map, done, box.maxWidth);
                      final children = <Widget>[];
                      // Se ve hasta el mundo que se está jugando y, apagados,
                      // los que siguen (mundos_adelante, del servidor; los
                      // mismos que se guardan para jugar sin conexión). Los
                      // demás aparecen a medida que se avanza.
                      var actual = map.zones.length - 1;
                      for (var zi = 0; zi < map.zones.length; zi++) {
                        final fin =
                            map.firstStopIndex(zi) + map.zones[zi].stops.length;
                        if (done < fin) {
                          actual = zi;
                          break;
                        }
                      }
                      final hasta = math.min(
                        map.zones.length - 1,
                        actual + PreguntasGuardadas.instancia.mundosAdelante,
                      );
                      for (var zi = 0; zi <= hasta; zi++) {
                        final zone = map.zones[zi];
                        final first = map.firstStopIndex(zi);
                        final reached = done >= first;
                        final paid = zi < state.zonesUnlocked;
                        children.add(
                          _ZoneBanner(
                            number: zi + 1,
                            zone: zone,
                            unlocked: reached && paid && zone.ready,
                            height: _bannerHeight,
                            onUnlock: reached && !paid && zone.ready
                                ? () => _askUnlock(zone)
                                : null,
                          ),
                        );
                        if (zone.ready) {
                          children.add(
                            _ZoneView(
                              zone: zone,
                              width: box.maxWidth,
                              firstIndex: first,
                              done: done,
                              bob: _bob,
                              avatar: PlayerAvatar(
                                characterId:
                                    state.mascot?.characterId ?? 'ovejita',
                                colorId: state.profile?.avatarColor,
                                size: 52,
                              ),
                              onStop: (si) => _openStop(map, zi, si),
                              misiones: EventosServidor.instancia.misionesDe(
                                zone.id,
                              ),
                              onMision: (m) => _openMision(map, zi, m),
                            ),
                          );
                        } else {
                          children.add(const _ComingSoon());
                        }
                      }
                      // reverse: la primera zona queda abajo y se sube.
                      return ListView(
                        controller: _scroll,
                        reverse: true,
                        padding: EdgeInsets.zero,
                        children: children,
                      );
                    },
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                      child: Row(
                        children: [
                          RoundIconButton(
                            icon: Icons.arrow_back_rounded,
                            color: PlayfulColors.orange,
                            tooltip: Interfaz.t(
                              'adventure.adventure_screen.atras',
                              'Atrás',
                            ),
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                          const Spacer(),
                          Container(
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
                                'adventure.adventure_screen.paradas',
                                '{1} / {2} paradas',
                                [done, map.totalStops],
                              ),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// Cartel con el nombre de la zona, a la entrada de cada zona.
class _ZoneBanner extends StatelessWidget {
  const _ZoneBanner({
    required this.number,
    required this.zone,
    required this.unlocked,
    required this.height,
    this.onUnlock,
  });

  final int number;
  final MapZone zone;
  final bool unlocked;
  final double height;

  /// Si la zona se alcanzó pero falta pagar para abrirla.
  final VoidCallback? onUnlock;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      color: const Color(0xFF8DC85A),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4D6),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: PlayfulColors.outline, width: 3),
          boxShadow: const [
            BoxShadow(color: Color(0x33000000), offset: Offset(0, 4)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              unlocked ? Icons.flag_rounded : Icons.lock_rounded,
              color: const Color(0xFF8A5A00),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Interfaz.f(
                      'adventure.adventure_screen.zona',
                      'Zona {1} · {2}',
                      [number, zone.name],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    zone.ready
                        ? zone.reference
                        : Interfaz.f(
                            'adventure.adventure_screen.proximamente',
                            '{1} · próximamente',
                            [zone.reference],
                          ),
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (onUnlock != null) ...[
              const SizedBox(width: 10),
              BotonServidor(
                id: 'adventure.adventure_screen.abrir_5',
                child: FilledButton.icon(
                  onPressed: onUnlock,
                  icon: const TalentoIcon(size: 20),
                  label: Text(
                    Interfaz.t(
                      'adventure.adventure_screen.abrir_5_2',
                      'Abrir · 5',
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: PlayfulColors.green,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ComingSoon extends StatelessWidget {
  const _ComingSoon();

  @override
  Widget build(BuildContext context) => Container(
    height: 160,
    color: const Color(0xFF8DC85A),
    alignment: Alignment.center,
    child: const Icon(Icons.cloud_rounded, size: 80, color: Colors.white),
  );
}

class _ZoneView extends StatelessWidget {
  const _ZoneView({
    required this.zone,
    required this.width,
    required this.firstIndex,
    required this.done,
    required this.bob,
    required this.avatar,
    required this.onStop,
    this.misiones = const [],
    required this.onMision,
  });

  final MapZone zone;
  final double width;
  final int firstIndex;
  final int done;
  final Animation<double> bob;
  final Widget avatar;
  final ValueChanged<int> onStop;
  final List<MisionSecreta> misiones;
  final ValueChanged<MisionSecreta> onMision;

  @override
  Widget build(BuildContext context) {
    final height = width * zone.height / zone.width;
    // Cuanto más paradas tiene un mundo, más chicos tienen que ser los
    // circulitos para no amontonarse. Sale de mapa.json.
    final size = width * zone.tamanoParada;
    final locked = done < firstIndex;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ColorFiltered(
              colorFilter: locked
                  ? const ColorFilter.matrix([
                      0.6, 0.3, 0.1, 0, 20, //
                      0.3, 0.6, 0.1, 0, 20, //
                      0.3, 0.3, 0.4, 0, 20, //
                      0, 0, 0, 1, 0,
                    ])
                  : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
              child: GameImage(zone.imagenFondo!, fit: BoxFit.fill),
            ),
          ),
          // Mundo por capas: encima del fondo liso va el camino y después
          // los dibujos. Todo viene del servidor, nada está en el código.
          if (zone.camino != null)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: CaminoPintado(
                    camino: zone.camino!,
                    color: locked
                        ? const Color(0x55FFFFFF)
                        : const Color(0xCCFFF3D6),
                  ),
                ),
              ),
            ),
          for (final ic in zone.iconosEnOrden)
            // `ancla` dice qué parte del dibujo cae sobre el punto: 1 lo
            // apoya en el piso, 0.5 lo centra.
            Positioned(
              left: (ic.x - ic.ancho / 2) * width,
              top: ic.y * height - ic.alto * height * ic.ancla,
              width: ic.ancho * width,
              height: ic.alto * height,
              child: IgnorePointer(
                child: Transform.flip(
                  flipX: ic.voltear,
                  child: GameImage(ic.imagen, fit: BoxFit.contain),
                ),
              ),
            ),
          for (var i = 0; i < zone.stops.length; i++)
            _StopMarker(
              stop: zone.stops[i],
              number: firstIndex + i + 1,
              status: firstIndex + i < done
                  ? _StopStatus.done
                  : (firstIndex + i == done
                        ? _StopStatus.current
                        : _StopStatus.locked),
              left: zone.stops[i].x * width - size / 2,
              top: zone.stops[i].y * height - size / 2,
              size: size,
              onTap: () => onStop(i),
            ),
          for (final m in misiones)
            _MarcaSecreta(
              mision: m,
              x:
                  (m.x ??
                      (zone.stops[m.parada.clamp(0, zone.stops.length - 1)].x +
                              0.1)
                          .clamp(0.08, 0.92)) *
                  width,
              y:
                  (m.y ??
                      (zone.stops[m.parada.clamp(0, zone.stops.length - 1)].y -
                              0.05)
                          .clamp(0.05, 0.95)) *
                  height,
              size: size,
              bob: bob,
              onTap: () => onMision(m),
            ),
          // La ovejita del jugador, saltando sobre la parada actual.
          if (done >= firstIndex && done < firstIndex + zone.stops.length)
            AnimatedBuilder(
              animation: bob,
              builder: (context, child) {
                final s = zone.stops[done - firstIndex];
                return Positioned(
                  left: s.x * width - 26,
                  top: s.y * height - size / 2 - 58 - bob.value * 8,
                  child: IgnorePointer(child: child!),
                );
              },
              child: avatar,
            ),
        ],
      ),
    );
  }
}
