import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_image.dart';
import '../comun/game_common.dart';
import '../../core/interfaz/interfaz.dart';

/// Toca rápido: "los zorritos que echan a perder las viñas" (Cantares 2:15).
/// Asoman zorritos por los pozos: tocarlos los espanta. Si asoma una oveja,
/// no hay que tocarla (resta 1). Cada vez asoman más rápido. Termina al
/// llegar a la meta o al acabarse el tiempo (35 a 40 segundos).
class TocaGame extends StatefulWidget {
  const TocaGame({super.key, required this.level, required this.onFinish});

  final int level;
  final GameFinished onFinish;

  @override
  State<TocaGame> createState() => _TocaGameState();
}

class _Hole {
  bool fox = true;
  double left = 0; // segundos que le quedan afuera
  bool hit = false;
}

class _TocaGameState extends State<TocaGame> {
  late final int _n = widget.level == 0 ? 6 : 9;
  late final List<_Hole?> _holes = List.filled(_n, null);
  late final int _goal = const [12, 15, 18, 22][widget.level];
  late final double _seconds = widget.level >= 2 ? 40 : 35;
  final _rnd = math.Random();
  int _score = 0;
  double _elapsed = 0;
  double _spawnIn = 0.6;
  Timer? _timer;
  bool _over = false;

  double get _pace => (_elapsed / _seconds).clamp(0.0, 1.0);

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) => _tick(0.05),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tick(double dt) {
    if (_over) return;
    _elapsed += dt;
    if (_elapsed >= _seconds) return _end();
    for (var i = 0; i < _n; i++) {
      final h = _holes[i];
      if (h == null) continue;
      h.left -= dt;
      if (h.left <= 0) _holes[i] = null;
    }
    _spawnIn -= dt;
    if (_spawnIn <= 0) {
      final free = [
        for (var i = 0; i < _n; i++)
          if (_holes[i] == null) i,
      ];
      if (free.isNotEmpty) {
        final stay =
            (const [1.6, 1.3, 1.05, 0.9][widget.level]) * (1 - 0.45 * _pace);
        _holes[free[_rnd.nextInt(free.length)]] = _Hole()
          ..fox = _rnd.nextDouble() > (widget.level == 0 ? 0.15 : 0.25)
          ..left = stay;
      }
      _spawnIn =
          (const [0.9, 0.75, 0.6, 0.5][widget.level]) * (1 - 0.5 * _pace);
    }
    setState(() {});
  }

  void _tap(int i) {
    final h = _holes[i];
    if (_over || h == null || h.hit) return;
    setState(() {
      h.hit = true;
      h.left = 0.3;
      _score = h.fox ? _score + 1 : math.max(0, _score - 1);
    });
    if (_score >= _goal) _end();
  }

  void _end() {
    if (_over) return;
    _over = true;
    _timer?.cancel();
    final r = _score / _goal;
    final stars = r >= 1 ? 3 : (r >= 0.6 ? 2 : (r >= 0.3 ? 1 : 0));
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) widget.onFinish(stars);
    });
  }

  @override
  Widget build(BuildContext context) {
    final left = math.max(0, (_seconds - _elapsed).ceil());
    return Column(
      children: [
        GamePrompt(
          Interfaz.t(
            'toca.toca_game.espanta_los_zorritos_de_la_vina',
            '¡Espanta los zorritos de la viña! No toques las ovejas.',
          ),
          trailing: Text(
            '$_score/$_goal · ${left}s',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFC5E1A5), Color(0xFF8BC34A)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF5D4037), width: 3),
            ),
            child: GridView.count(
              crossAxisCount: 3,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              children: [
                for (var i = 0; i < _n; i++)
                  GestureDetector(
                    onTapDown: (_) => _tap(i),
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        Positioned(
                          left: 4,
                          right: 4,
                          bottom: 4,
                          height: 36,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF5D4037),
                              borderRadius: const BorderRadius.all(
                                Radius.elliptical(60, 20),
                              ),
                              border: Border.all(
                                color: const Color(0xFF3E2723),
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          left: 0,
                          child: SizedBox(
                            width: 34,
                            height: 34,
                            child: GameImage(gameAsset('comida/uvas')),
                          ),
                        ),
                        AnimatedSlide(
                          duration: const Duration(milliseconds: 150),
                          offset: _holes[i] == null
                              ? const Offset(0, 0.9)
                              : Offset.zero,
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 150),
                            opacity: _holes[i] == null ? 0 : 1,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                10,
                                10,
                                10,
                                14,
                              ),
                              child: _holes[i] == null
                                  ? const SizedBox.expand()
                                  : Transform.rotate(
                                      angle: _holes[i]!.hit ? 0.5 : 0,
                                      child: GameImage(
                                        gameAsset(
                                          _holes[i]!.fox
                                              ? 'animales/zorro'
                                              : 'animales/oveja',
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
