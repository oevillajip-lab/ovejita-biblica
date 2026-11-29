import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/game_image.dart';
import 'game_common.dart';

/// Niños: la ovejita corre sola; con un toque salta. Junta espigas y
/// monedas y esquiva los obstáculos. Tiene 3 vidas (los más chicos no pierden).
class CarreraGame extends StatefulWidget {
  const CarreraGame({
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
  State<CarreraGame> createState() => _CarreraGameState();
}

class _Thing {
  _Thing(this.asset, this.obstacle, this.x, this.y);

  final String asset;
  final bool obstacle;
  double x; // en anchos de pantalla
  final double y; // 0 = suelo, 1 = altura de salto
  bool done = false;
}

class _CarreraGameState extends State<CarreraGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _rnd = math.Random();
  late final List<String> _obstacles = (widget.config['obstaculos'] as List)
      .cast<String>();
  late final List<String> _prizes = (widget.config['premios'] as List)
      .cast<String>();
  late final double _duration = widget.easy ? 25 : 30;
  late final double _speed = widget.easy ? 0.32 : 0.42; // anchos por segundo

  final List<_Thing> _things = [];
  double _elapsed = 0;
  double _scroll = 0;
  double _jumpY = 0; // altura actual (0 a ~1.2)
  double _jumpV = 0;
  double _spawnIn = 1.2;
  double _stumble = 0;
  int _hearts = 3;
  int _collected = 0;
  Duration _last = Duration.zero;
  bool _finished = false;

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

  void _jump() {
    if (_jumpY <= 0.001 && !_finished) _jumpV = 3.6;
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    if (_finished) return;
    _elapsed += dt;
    final speed = _speed + _elapsed * 0.004;
    _scroll += speed * dt;
    _stumble = math.max(0, _stumble - dt);

    // Salto con gravedad.
    if (_jumpV != 0 || _jumpY > 0) {
      _jumpY += _jumpV * dt;
      _jumpV -= 9 * dt;
      if (_jumpY <= 0) {
        _jumpY = 0;
        _jumpV = 0;
      }
    }

    _spawnIn -= dt;
    if (_spawnIn <= 0) {
      if (_rnd.nextDouble() < 0.6) {
        _things.add(
          _Thing(_obstacles[_rnd.nextInt(_obstacles.length)], true, 1.1, 0),
        );
        if (_rnd.nextBool()) {
          _things.add(
            _Thing(_prizes[_rnd.nextInt(_prizes.length)], false, 1.1, 0.9),
          );
        }
      } else {
        for (var i = 0; i < 3; i++) {
          _things.add(
            _Thing(
              _prizes[_rnd.nextInt(_prizes.length)],
              false,
              1.1 + i * 0.12,
              _rnd.nextBool() ? 0 : 0.7,
            ),
          );
        }
      }
      _spawnIn = (widget.easy ? 1.9 : 1.5) + _rnd.nextDouble() * 0.9;
    }

    for (final t in _things) {
      t.x -= speed * dt;
      // La ovejita está en x = 0.22.
      if (!t.done && (t.x - 0.22).abs() < 0.07) {
        final high = _jumpY > 0.45;
        if (t.obstacle && !high) {
          t.done = true;
          _stumble = 0.6;
          if (!widget.easy) _hearts--;
        } else if (!t.obstacle && ((t.y > 0.4) == high || t.y == 0 && !high)) {
          t.done = true;
          _collected++;
        }
      }
    }
    _things.removeWhere((t) => t.x < -0.2 || (t.done && !t.obstacle));
    if (_hearts <= 0 || _elapsed >= _duration) _finish();
    setState(() {});
  }

  void _finish() {
    _finished = true;
    _ticker.stop();
    final stars = widget.easy
        ? (_collected >= 8 ? 3 : (_collected >= 4 ? 2 : 1))
        : math.max(1, _hearts);
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) widget.onFinish(stars);
    });
  }

  @override
  Widget build(BuildContext context) {
    final left = math.max(0, (_duration - _elapsed).ceil());
    final pose = _stumble > 0
        ? 'tropezar'
        : _jumpY > 0.05
        ? 'saltar'
        : ((_elapsed * 8).floor().isEven ? 'correr-1' : 'correr-2');
    return Column(
      children: [
        GamePrompt(
          widget.config['pedido'] as String,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!widget.easy) HeartsRow(left: _hearts),
              const SizedBox(width: 8),
              Text(
                '$_collected · ${left}s',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2E7D32),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth - 24;
              final h = box.maxHeight - 12;
              final ground = h * 0.86;
              final sheep = w * 0.26;
              final thing = w * 0.13;
              final jumpPx = h * 0.32;
              final bgW = h * 3; // fondos 3:1
              final offset = (_scroll * w) % bgW;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) => _jump(),
                child: Container(
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      for (var i = 0; i < (w / bgW).ceil() + 2; i++)
                        Positioned(
                          left: i * bgW - offset,
                          top: 0,
                          width: bgW + 1,
                          height: h,
                          child: GameImage(
                            widget.config['fondo'] as String,
                            fit: BoxFit.fill,
                          ),
                        ),
                      for (final t in _things)
                        Positioned(
                          left: t.x * w - thing / 2,
                          top: ground - thing - t.y * jumpPx,
                          width: thing,
                          height: thing,
                          child: Opacity(
                            opacity: t.done ? 0.4 : 1,
                            child: GameImage(gameAsset(t.asset)),
                          ),
                        ),
                      Positioned(
                        left: 0.22 * w - sheep / 2,
                        top: ground - sheep * 0.8 - _jumpY * jumpPx,
                        width: sheep,
                        child: GameImage(
                          gameAsset('carrera/${widget.characterId}/$pose'),
                        ),
                      ),
                      if (_elapsed < 2.5)
                        const Positioned(
                          left: 0,
                          right: 0,
                          top: 16,
                          child: Center(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Color(0xE6FFFFFF),
                                borderRadius: BorderRadius.all(
                                  Radius.circular(14),
                                ),
                              ),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                child: Text(
                                  'Toca la pantalla para saltar',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF2B2B2B),
                                  ),
                                ),
                              ),
                            ),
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
