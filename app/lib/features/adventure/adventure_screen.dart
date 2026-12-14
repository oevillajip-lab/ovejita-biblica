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
import '../../core/ui/icono_juego.dart';

part 'widgets/paradas.dart';
part 'widgets/precio.dart';
part 'widgets/zona.dart';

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

  /// Precio del mundo por abrir (depende de las estrellas): se pide una vez y
  /// se vuelve a pedir al volver de una parada o al abrir un mundo.
  PrecioMundo? _precio;
  bool _precioPedido = false;

  void _pedirPrecio(AppState app) {
    if (_precioPedido || app.offline) return;
    _precioPedido = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final precio = await app.precioMundo();
      if (mounted) setState(() => _precio = precio);
    });
  }

  void _olvidarPrecio() {
    _precio = null;
    _precioPedido = false;
  }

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
    final precio = _precio ?? await app.precioMundo();
    if (!mounted) return false;
    if (precio == null) {
      showGameToast(
        context,
        Interfaz.t(
          'adventure.adventure_screen.no_se_pudo_ver_el_precio',
          'No se pudo ver el precio. Intenta de nuevo.',
        ),
      );
      return false;
    }
    final coins = app.config.economy.coins;
    final enough = app.talentos >= precio.costo;
    final ok = await showGameDialog(
      context,
      picture: _TablaPrecio(precio: precio),
      title: Interfaz.f('adventure.adventure_screen.abrir', 'Abrir «{1}»', [
        zone.name,
      ]),
      message: precio.costo == 0
          ? Interfaz.t(
              'adventure.adventure_screen.gratis_por_tus_estrellas',
              '¡Gratis por tus estrellas!',
            )
          : enough
          ? Interfaz.f('adventure.adventure_screen.tienes', 'Tienes {1} {2}.', [
              app.talentos,
              coins,
            ])
          : Interfaz.f(
              'adventure.adventure_screen.te_faltan',
              'Te faltan {1} {2}. Gánalos en paradas y misiones.',
              [precio.costo - app.talentos, coins],
            ),
      confirmLabel: !enough
          ? Interfaz.t('adventure.adventure_screen.entendido', 'Entendido')
          : precio.costo == 0
          ? Interfaz.t(
              'adventure.adventure_screen.abrir_gratis',
              '¡Abrir gratis!',
            )
          : Interfaz.f(
              'adventure.adventure_screen.abrir_por',
              'Abrir por {1} {2}',
              [precio.costo, coins],
            ),
      cancelLabel: enough
          ? Interfaz.t('adventure.adventure_screen.ahora_no', 'Ahora no')
          : null,
    );
    if (!enough) return false;
    if (ok != true || !mounted) return false;
    final error = await app.unlockZone();
    if (!mounted) return false;
    setState(_olvidarPrecio);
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
    // Al volver pudo haber ganado estrellas: el precio se vuelve a pedir.
    if (mounted) setState(_olvidarPrecio);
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
                        final porAbrir = reached && !paid && zone.ready;
                        if (porAbrir) _pedirPrecio(state);
                        var ganadas = 0;
                        for (var i = 0; i < zone.stops.length; i++) {
                          ganadas += state.mapStars[first + i] ?? 0;
                        }
                        children.add(
                          _ZoneBanner(
                            number: zi + 1,
                            zone: zone,
                            unlocked: reached && paid && zone.ready,
                            height: _bannerHeight,
                            ganadas: ganadas,
                            posibles: reached && zone.ready
                                ? zone.stops.length * 3
                                : 0,
                            precio: porAbrir ? _precio : null,
                            onUnlock: porAbrir ? () => _askUnlock(zone) : null,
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
                              estrellas: state.mapStars,
                            ),
                          );
                        } else {
                          children.add(const _ComingSoon());
                        }
                      }
                      if (state.offline && hasta < map.zones.length - 1) {
                        children.add(const _ConectateParaMas());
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
