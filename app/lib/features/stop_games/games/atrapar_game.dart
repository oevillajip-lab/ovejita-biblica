import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/game_image.dart';
import 'game_common.dart';

/// Niños: caen cosas del cielo; se arrastra a la ovejita para atrapar las
/// buenas (maná, frutas, peces) y esquivar las malas.
class AtraparGame extends StatefulWidget {
  const AtraparGame({
    super.key,
    required this.config,
    required this.easy,
    required this.characterId,
    required this.onFinish,
  });

  final Map<String, dynamic> config;
  final bool easy;
  final String characterId;
  final GameFinished onFinish;

  @override
  State<AtraparGame> createState() => _AtraparGameState();
}

class _Falling {
  _Falling(this.asset, this.good, this.x, this.speed);

  final String asset;
  final bool good;
  final double x; // 0 a 1
  final double speed; // altura de pantalla por segundo
  double y = -0.1;
  bool done = false;
}

class _AtraparGameState extends State<AtraparGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _rnd = math.Random();
  final List<_Falling> _items = [];
  late final List<String> _good = (widget.config['buenos'] as List)
      .cast<String>();
  late final List<String> _bad = widget.easy
      ? const []
      : (widget.config['malos'] as List? ?? const []).cast<String>();
  late final int _goal = widget.easy ? 8 : 12;
  late final double _duration = widget.easy ? 30 : 28;

  double _player = 0.5;
  int _caught = 0;
  int _hits = 0;
  double _elapsed = 0;
  double _spawnIn = 0;
  Duration _last = Duration.zero;
  bool _finished = false;
  double _flash = 0;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    if (_finished) return;
    _elapsed += dt;
    _spawnIn -= dt;
    _flash = math.max(0, _flash - dt * 3);
    if (_spawnIn <= 0) {
      final bad = _bad.isNotEmpty && _rnd.nextDouble() < 0.28;
      final list = bad ? _bad : _good;
      final speed =
          (widget.easy ? 0.22 : 0.3) +
          _rnd.nextDouble() * 0.12 +
          _elapsed * 0.004;
      _items.add(
        _Falling(
          list[_rnd.nextInt(list.length)],
          !bad,
          0.08 + _rnd.nextDouble() * 0.84,
          speed,
        ),
      );
      _spawnIn = (widget.easy ? 1.1 : 0.85) + _rnd.nextDouble() * 0.4;
    }
    for (final it in _items) {
      it.y += it.speed * dt;
      // La ovejita ocupa abajo, entre 0.78 y 0.92 de alto.
      if (!it.done &&
          it.y > 0.76 &&
          it.y < 0.9 &&
          (it.x - _player).abs() < 0.13) {
        it.done = true;
        if (it.good) {
          _caught++;
        } else {
          _hits++;
          _flash = 1;
        }
      }
    }
    _items.removeWhere((it) => it.done || it.y > 1.1);
    if (_caught >= _goal || _elapsed >= _duration) _finish();
    setState(() {});
  }

  void _finish() {
    _finished = true;
    _ticker.stop();
    final ratio = _caught / _goal;
    final stars = ratio >= 1 && _hits <= 1 ? 3 : (ratio >= 0.6 ? 2 : 1);
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) widget.onFinish(stars);
    });
  }

  Color get _bg {
    final hex = (widget.config['fondo'] as String? ?? '#BFE6F7').replaceAll(
      '#',
      '',
    );
    return Color(int.parse('FF$hex', radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    final left = math.max(0, (_duration - _elapsed).ceil());
    return Column(
      children: [
        GamePrompt(
          widget.config['pedido'] as String,
          trailing: Text(
            '$_caught/$_goal · ${left}s',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF2E7D32),
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth;
              final h = box.maxHeight;
              final item = math.min(w, h) * 0.15;
              final sheep = w * 0.3;
              return GestureDetector(
                onPanUpdate: (d) => setState(
                  () => _player = (_player + d.delta.dx / w).clamp(0.08, 0.92),
                ),
                onTapDown: (d) => setState(
                  () => _player = (d.localPosition.dx / w).clamp(0.08, 0.92),
                ),
                child: Container(
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  decoration: BoxDecoration(
                    color: Color.lerp(
                      _bg,
                      const Color(0xFFFF8A80),
                      _flash * 0.5,
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: h * 0.08,
                        child: const ColoredBox(color: Color(0xFF8DC85A)),
                      ),
                      for (final it in _items)
                        Positioned(
                          left: it.x * (w - 24) - item / 2,
                          top: it.y * h - item / 2,
                          width: item,
                          height: item,
                          child: GameImage(gameAsset(it.asset)),
                        ),
                      Positioned(
                        left: _player * (w - 24) - sheep / 2,
                        top: h * 0.78 - sheep * 0.35,
                        width: sheep,
                        child: GameImage(
                          gameAsset('carrera/${widget.characterId}/saltar'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
