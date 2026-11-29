import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/profile/age_group.dart';
import '../../features/adventure/adventure_map.dart';
import '../../features/stop_games/games/rompecabezas_game.dart';
import '../minigame_shell.dart';

/// Rompecabezas de una parte de las ilustraciones del mapa, al azar.
///   3 a 6 años: 4 piezas · 7 a 11: 9 · 12 a 17: 16 · adultos: 25.
class RompecabezasScreen extends StatefulWidget {
  const RompecabezasScreen({super.key});

  @override
  State<RompecabezasScreen> createState() => _RompecabezasScreenState();
}

class _RompecabezasScreenState extends State<RompecabezasScreen> {
  final Future<AdventureMap> _map = AdventureMap.load();

  @override
  Widget build(BuildContext context) {
    final age = AppScope.of(context).ageGroup;
    final (side, seconds) = switch (age) {
      AgeGroup.kids3to6 => (2, 90),
      AgeGroup.kids7to11 => (3, 120),
      AgeGroup.teens12to17 => (4, 150),
      AgeGroup.adults => (5, 210),
    };
    return MinigameShell(
      title: 'Rompecabezas',
      description:
          'Toca una pieza y después otra para cambiarlas de lugar. '
          'Arma la imagen antes de que se acabe el tiempo ($side × $side piezas).',
      builder: (context, onFinish) => _RandomPuzzle(
        map: _map,
        side: side,
        seconds: seconds,
        onFinish: onFinish,
      ),
    );
  }
}

/// Elige una vez la imagen de cada partida.
class _RandomPuzzle extends StatefulWidget {
  const _RandomPuzzle({
    required this.map,
    required this.side,
    required this.seconds,
    required this.onFinish,
  });

  final Future<AdventureMap> map;
  final int side;
  final int seconds;
  final void Function(int stars) onFinish;

  @override
  State<_RandomPuzzle> createState() => _RandomPuzzleState();
}

class _RandomPuzzleState extends State<_RandomPuzzle> {
  (MapZone, MapStop)? _pick;

  @override
  void initState() {
    super.initState();
    widget.map.then((map) {
      final rnd = math.Random();
      final zones = map.zones.where((z) => z.ready).toList();
      final zone = zones[rnd.nextInt(zones.length)];
      final stop = zone.stops[rnd.nextInt(zone.stops.length)];
      if (mounted) setState(() => _pick = (zone, stop));
    });
  }

  @override
  Widget build(BuildContext context) {
    final pick = _pick;
    if (pick == null) return const Center(child: CircularProgressIndicator());
    final (zone, stop) = pick;
    return RompecabezasGame(
      image: zone.image!,
      side: widget.side,
      seconds: widget.seconds,
      prompt: stop.title,
      source: Rect.fromCenter(
        center: Offset(stop.x, stop.y),
        width: 0.85,
        height: 0.85 * zone.width / zone.height,
      ),
      onFinish: widget.onFinish,
    );
  }
}
