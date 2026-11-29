import 'dart:math' as math;

import '../../core/ui/game_image.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import '../bible/bible_reader_screen.dart';
import '../bible/bible_repository.dart';
import 'adventure_map.dart';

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

  Future<void> _openStop(AdventureMap map, int zoneIndex, int stopIndex) async {
    final prefs = AppScope.of(context).preferences;
    final global = map.firstStopIndex(zoneIndex) + stopIndex;
    final done = prefs.mapStopsDone;
    final stop = map.zones[zoneIndex].stops[stopIndex];
    final repo = BibleRepository();
    final book = await repo.book(stop.bookId);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${map.zones[zoneIndex].name} · Parada ${stopIndex + 1}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                stop.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              if (book != null) ...[
                const SizedBox(height: 4),
                Text(
                  '${book.name} ${stop.chapter}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontStyle: FontStyle.italic,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              if (global > done)
                const Text(
                  'Completa la parada anterior para abrir esta.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: AppColors.textPrimary),
                )
              else ...[
                if (book != null)
                  AppButton(
                    label: 'Leer la historia',
                    color: PlayfulColors.blue,
                    icon: const Icon(Icons.menu_book_rounded),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => BibleReaderScreen(
                            repository: repo,
                            book: book,
                            chapter: stop.chapter,
                          ),
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 12),
                if (global == done)
                  AppButton(
                    label: '¡Listo! Ya la leí',
                    color: PlayfulColors.green,
                    icon: const Icon(Icons.check_rounded),
                    onPressed: () {
                      prefs.setMapStopsDone(done + 1);
                      Navigator.pop(context);
                    },
                  )
                else
                  const Text(
                    '¡Ya completaste esta parada!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2E7D32),
                    ),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'Pronto cada parada tendrá su historia animada y un minijuego.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final prefs = state.preferences;
    return Scaffold(
      backgroundColor: const Color(0xFF8DC85A),
      body: FutureBuilder<AdventureMap>(
        future: _map,
        builder: (context, snap) {
          final map = snap.data;
          if (map == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListenableBuilder(
            listenable: prefs,
            builder: (context, _) {
              final done = prefs.mapStopsDone;
              return Stack(
                children: [
                  LayoutBuilder(
                    builder: (context, box) {
                      _scrollToCurrent(map, done, box.maxWidth);
                      final children = <Widget>[];
                      for (var zi = 0; zi < map.zones.length; zi++) {
                        final zone = map.zones[zi];
                        final first = map.firstStopIndex(zi);
                        final unlocked = done >= first;
                        children.add(
                          _ZoneBanner(
                            number: zi + 1,
                            zone: zone,
                            unlocked: unlocked && zone.ready,
                            height: _bannerHeight,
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
                            tooltip: 'Atrás',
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
                              '$done / ${map.totalStops} paradas',
                              style: const TextStyle(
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
  });

  final int number;
  final MapZone zone;
  final bool unlocked;
  final double height;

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
                    'Zona $number · ${zone.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    zone.ready
                        ? zone.reference
                        : '${zone.reference} · próximamente',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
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
  });

  final MapZone zone;
  final double width;
  final int firstIndex;
  final int done;
  final Animation<double> bob;
  final Widget avatar;
  final ValueChanged<int> onStop;

  @override
  Widget build(BuildContext context) {
    final height = width * zone.height / zone.width;
    final size = width * 0.15;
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
              child: GameImage(zone.image!, fit: BoxFit.fill),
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

enum _StopStatus { done, current, locked }

class _StopMarker extends StatelessWidget {
  const _StopMarker({
    required this.stop,
    required this.number,
    required this.status,
    required this.left,
    required this.top,
    required this.size,
    required this.onTap,
  });

  final MapStop stop;
  final int number;
  final _StopStatus status;
  final double left;
  final double top;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Widget child) = switch (status) {
      _StopStatus.done => (
        PlayfulColors.green,
        Icon(Icons.check_rounded, color: Colors.white, size: size * 0.55),
      ),
      _StopStatus.current => (
        PlayfulColors.yellow,
        Text(
          '$number',
          style: TextStyle(
            fontSize: size * 0.4,
            fontWeight: FontWeight.w800,
            color: PlayfulColors.outline,
          ),
        ),
      ),
      _StopStatus.locked => (
        const Color(0xFFE3DED3),
        Icon(
          Icons.lock_rounded,
          color: const Color(0xFF6F6A60),
          size: size * 0.4,
        ),
      ),
    };
    return Positioned(
      left: left,
      top: top,
      width: size,
      height: size,
      child: Semantics(
        button: true,
        label: 'Parada $number: ${stop.title}',
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              border: Border.all(color: PlayfulColors.outline, width: 3.5),
              boxShadow: const [
                BoxShadow(color: Color(0x55000000), offset: Offset(0, 4)),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
