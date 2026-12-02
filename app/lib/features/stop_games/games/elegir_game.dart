import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_style.dart';
import '../../../core/ui/game_image.dart';
import 'game_common.dart';
import '../../../core/sound/vibrar.dart';
import '../../../core/ui/glifo.dart';

/// Niños: "¡Sube a los leones al arca!" → tocar los dibujos correctos entre
/// varios. Los aciertos se marcan en verde; un error hace temblar el dibujo.
/// Si el pedido es subir animales al arca, el arca se ve arriba y cada animal
/// elegido camina hasta la puerta y entra. Tiene reloj.
class ElegirGame extends StatefulWidget {
  const ElegirGame({
    super.key,
    required this.config,
    required this.easy,
    required this.onFinish,
    this.seconds,
  });

  final Map<String, dynamic> config;
  final bool easy;
  final GameFinished onFinish;

  /// Tiempo para encontrar todos (por defecto 45 s, o 60 s los más chicos).
  final int? seconds;

  @override
  State<ElegirGame> createState() => _ElegirGameState();
}

/// Un animal camino al arca.
class _Walker {
  _Walker(this.asset, this.from, this.to);
  final String asset;
  final Offset from;
  final Offset to;
  double t = 0;
}

class _ElegirGameState extends State<ElegirGame>
    with SingleTickerProviderStateMixin {
  late final List<String> _correct = (widget.config['correctos'] as List)
      .cast<String>();
  late final List<String> _items;
  final Set<String> _found = {};
  String? _wrong;
  int _mistakes = 0;
  bool _over = false;

  final _stackKey = GlobalKey();
  final _doorKey = GlobalKey();
  final Map<String, GlobalKey> _tileKeys = {};
  final List<_Walker> _walkers = [];
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  bool get _toArk {
    final destino = widget.config['destino'] as String?;
    final pedido = (widget.config['pedido'] as String? ?? '').toLowerCase();
    return destino == 'arca' ||
        pedido.contains('arca') ||
        pedido.contains('suban');
  }

  @override
  void initState() {
    super.initState();
    final others = (widget.config['otros'] as List).cast<String>().toList()
      ..shuffle();
    final total = widget.easy ? 4 : 6;
    _items = [..._correct, ...others.take(math.max(0, total - _correct.length))]
      ..shuffle();
    for (final i in _items) {
      _tileKeys[i] = GlobalKey();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    for (final w in _walkers) {
      w.t += dt / 1.6;
    }
    _walkers.removeWhere((w) => w.t >= 1);
    if (_walkers.isEmpty) {
      _ticker.stop();
      _last = Duration.zero;
    }
    setState(() {});
  }

  Offset? _center(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || stack == null) return null;
    return box.localToGlobal(box.size.center(Offset.zero), ancestor: stack);
  }

  void _tap(String item) {
    if (_found.contains(item) || _over) return;
    if (_correct.contains(item)) {
      setState(() => _found.add(item));
      if (_toArk) {
        final from = _center(_tileKeys[item]!);
        final to = _center(_doorKey);
        if (from != null && to != null) {
          _walkers.add(_Walker(item, from, to));
          if (!_ticker.isActive) _ticker.start();
        }
      }
      if (_found.length == _correct.length) {
        _over = true;
        Future.delayed(Duration(milliseconds: _toArk ? 1800 : 700), () {
          if (mounted) {
            widget.onFinish(_mistakes == 0 ? 3 : (_mistakes <= 2 ? 2 : 1));
          }
        });
      }
    } else {
      Vibrar.suave();
      setState(() {
        _wrong = item;
        _mistakes++;
      });
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) setState(() => _wrong = null);
      });
    }
  }

  void _timeUp() {
    if (_over) return;
    _over = true;
    final ratio = _found.length / _correct.length;
    widget.onFinish(ratio >= 0.99 ? 2 : (ratio >= 0.5 ? 1 : 0));
  }

  @override
  Widget build(BuildContext context) {
    final cols = widget.easy ? 2 : 3;
    final grid = GridView.count(
      crossAxisCount: cols,
      padding: const EdgeInsets.all(16),
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
      children: [
        for (final item in _items)
          _Tile(
            key: _tileKeys[item],
            asset: gameAsset(item),
            found: _found.contains(item),
            hidden: _toArk && _found.contains(item),
            wrong: _wrong == item,
            onTap: () => _tap(item),
          ),
      ],
    );
    return Column(
      children: [
        GamePrompt(
          widget.config['pedido'] as String,
          trailing: Text(
            '${_found.length}/${_correct.length}',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Color(0xFF2E7D32),
            ),
          ),
        ),
        GameClock(
          seconds: widget.seconds ?? (widget.easy ? 60 : 45),
          running: !_over,
          onEnd: _timeUp,
        ),
        Expanded(
          child: Stack(
            key: _stackKey,
            children: [
              Column(
                children: [
                  if (_toArk)
                    SizedBox(
                      height: 170,
                      child: Stack(
                        alignment: Alignment.bottomCenter,
                        children: [
                          const Positioned.fill(
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 24),
                              child: GameImage(
                                'assets/juegos/arca/completa.png',
                              ),
                            ),
                          ),
                          // Puerta del arca: a donde caminan los animales.
                          Positioned(
                            bottom: 34,
                            child: SizedBox(
                              key: _doorKey,
                              width: 10,
                              height: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Expanded(child: grid),
                ],
              ),
              for (final w in _walkers)
                Builder(
                  builder: (context) {
                    final size = 90 * (1 - 0.55 * w.t);
                    final p = Offset.lerp(w.from, w.to, w.t)!;
                    final hop = math.sin(w.t * math.pi * 8).abs() * 10;
                    return Positioned(
                      left: p.dx - size / 2,
                      top: p.dy - size / 2 - hop,
                      width: size,
                      height: size,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: w.t > 0.85 ? (1 - w.t) / 0.15 : 1,
                          child: Transform.flip(
                            flipX: w.to.dx < w.from.dx,
                            child: GameImage(gameAsset(w.asset)),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.asset,
    required this.found,
    required this.wrong,
    required this.onTap,
    this.hidden = false,
  });

  final String asset;
  final bool found;
  final bool wrong;

  /// El animal ya se fue caminando al arca.
  final bool hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        key: ValueKey(wrong),
        tween: Tween(begin: 0, end: wrong ? 1 : 0),
        duration: const Duration(milliseconds: 450),
        builder: (context, t, child) => Transform.translate(
          offset: Offset(math.sin(t * math.pi * 6) * 10 * (1 - t), 0),
          child: child,
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: found
                ? const Color(0xFFDFF5D8)
                : (wrong ? const Color(0xFFFDE0DE) : Colors.white),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: found
                  ? const Color(0xFF2E7D32)
                  : (wrong ? const Color(0xFFC62828) : PlayfulColors.outline),
              width: 3,
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedOpacity(
                  opacity: hidden ? 0.15 : 1,
                  duration: const Duration(milliseconds: 300),
                  child: GameImage(asset),
                ),
              ),
              if (found)
                const Positioned(
                  right: 0,
                  top: 0,
                  child: GlifoIcon(
                    Glifo.listo,
                    color: Color(0xFF2E7D32),
                    size: 30,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
