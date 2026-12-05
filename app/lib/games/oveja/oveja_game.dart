import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_image.dart';
import '../comun/game_common.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// La oveja perdida (tipo viborita): el pastor guía al rebaño y junta las
/// ovejitas perdidas (Lucas 15). Cada oveja se suma a la fila. No hay que
/// chocar los bordes ni la propia fila. Cada vez va más rápido.
class OvejaGame extends StatefulWidget {
  const OvejaGame({super.key, required this.level, required this.onFinish});

  final int level;
  final GameFinished onFinish;

  @override
  State<OvejaGame> createState() => _OvejaGameState();
}

class _OvejaGameState extends State<OvejaGame> {
  static const _cols = 10, _rows = 13;
  late final int _goal = const [6, 10, 14, 18][widget.level];
  late final double _seconds = const [60.0, 70.0, 80.0, 80.0][widget.level];
  final _rnd = math.Random();
  final List<(int, int)> _body = [(5, 8), (5, 9), (5, 10)];
  (int, int) _dir = (0, -1);
  (int, int) _next = (0, -1);
  (int, int) _sheep = (2, 3);
  int _found = 0;
  double _elapsed = 0, _acc = 0;
  Timer? _timer;
  bool _over = false;

  double get _step => math.max(
    0.11,
    (const [0.42, 0.34, 0.27, 0.22][widget.level]) - _found * 0.012,
  );

  @override
  void initState() {
    super.initState();
    _placeSheep();
    _timer = Timer.periodic(
      const Duration(milliseconds: 40),
      (_) => _tick(0.04),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _placeSheep() {
    do {
      _sheep = (_rnd.nextInt(_cols), _rnd.nextInt(_rows));
    } while (_body.contains(_sheep));
  }

  void _turn((int, int) d) {
    if (d.$1 == -_dir.$1 && d.$2 == -_dir.$2) return;
    _next = d;
  }

  void _tick(double dt) {
    if (_over) return;
    _elapsed += dt;
    _acc += dt;
    if (_elapsed >= _seconds) return _end();
    if (_acc < _step) return;
    _acc = 0;
    _dir = _next;
    final head = (_body.first.$1 + _dir.$1, _body.first.$2 + _dir.$2);
    final wall =
        head.$1 < 0 || head.$1 >= _cols || head.$2 < 0 || head.$2 >= _rows;
    if (wall || _body.sublist(0, _body.length - 1).contains(head)) {
      // Los más chicos no pierden: el pastor solo se frena y gira.
      if (widget.level == 0) {
        _next = (_dir.$2, -_dir.$1);
        setState(() {});
        return;
      }
      return _end();
    }
    _body.insert(0, head);
    if (head == _sheep) {
      _found++;
      if (_found >= _goal) return _end();
      _placeSheep();
    } else {
      _body.removeLast();
    }
    setState(() {});
  }

  void _end() {
    if (_over) return;
    _over = true;
    _timer?.cancel();
    final r = _found / _goal;
    final stars = r >= 1 ? 3 : (r >= 0.6 ? 2 : (r >= 0.3 ? 1 : 0));
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) widget.onFinish(stars);
    });
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final left = math.max(0, (_seconds - _elapsed).ceil());
    return Column(
      children: [
        GamePrompt(
          Interfaz.f(
            'oveja.oveja_game.junta_ovejitas_perdidas',
            'Junta {1} ovejitas perdidas',
            [_goal],
          ),
          trailing: Text(
            '$_found/$_goal · ${left}s',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
        Expanded(
          child: GestureDetector(
            onPanEnd: (d) {
              final v = d.velocity.pixelsPerSecond;
              if (v.dx.abs() > v.dy.abs()) {
                _turn(v.dx > 0 ? (1, 0) : (-1, 0));
              } else {
                _turn(v.dy > 0 ? (0, 1) : (0, -1));
              }
            },
            child: LayoutBuilder(
              builder: (context, box) {
                final cell = math.min(
                  box.maxWidth / _cols,
                  box.maxHeight / _rows,
                );
                Widget at((int, int) p, Widget child) => Positioned(
                  left: p.$1 * cell,
                  top: p.$2 * cell,
                  width: cell,
                  height: cell,
                  child: child,
                );
                return Center(
                  child: Container(
                    width: cell * _cols,
                    height: cell * _rows,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCEDC8),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF5D4037),
                        width: 3,
                      ),
                    ),
                    child: Stack(
                      children: [
                        at(_sheep, GameImage(gameAsset('animales/oveja'))),
                        for (var i = _body.length - 1; i >= 1; i--)
                          at(
                            _body[i],
                            Padding(
                              padding: EdgeInsets.all(cell * 0.06),
                              child: GameImage(gameAsset('animales/oveja')),
                            ),
                          ),
                        at(
                          _body.first,
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFE082),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFF5D4037),
                                width: 2,
                              ),
                            ),
                            child: Icon(
                              Icons.person_rounded,
                              size: cell * 0.8,
                              color: const Color(0xFF6D4C41),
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
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Row(
            children: [
              for (final (icon, d) in const [
                (Icons.arrow_back_rounded, (-1, 0)),
                (Icons.arrow_upward_rounded, (0, -1)),
                (Icons.arrow_downward_rounded, (0, 1)),
                (Icons.arrow_forward_rounded, (1, 0)),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: BotonServidor(
                      id: 'oveja.oveja_game.boton',
                      child: FilledButton(
                        onPressed: () => _turn(d),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF7CB342),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Icon(icon, size: 30),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
