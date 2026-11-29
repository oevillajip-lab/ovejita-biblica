import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_scope.dart';
import '../../../core/mascot/mascot_mood.dart';
import '../../mascot/mascot_avatar.dart';
import 'game_kit.dart';

/// El laberinto: el pueblo sale de Egipto (Éxodo 14). Tocas un lugar del
/// laberinto y tu ovejita corre hasta ahí por los caminos. Desde el nivel 2
/// un carro egipcio te persigue. Junta jarras y espigas y llega a la salida.
class LaberintoGame extends StatefulWidget {
  const LaberintoGame({
    super.key,
    required this.ageLevel,
    required this.startLevel,
    required this.onRun,
    this.showIntro = true,
  });

  final int ageLevel;
  final int startLevel;
  final RunFinished onRun;
  final bool showIntro;

  @override
  State<LaberintoGame> createState() => _LaberintoGameState();
}

typedef _C = (int, int);

class _LaberintoGameState extends State<LaberintoGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _rnd = math.Random();
  Duration _last = Duration.zero;

  bool _intro = true, _over = false;
  double _clock = 0;
  int _hearts = 3, _espigas = 0;
  String? _banner;
  double _bannerT = 0;

  late final int _mw = math.min(
    9,
    4 + widget.startLevel ~/ 2 + (widget.ageLevel >= 2 ? 1 : 0),
  );
  late final int _mh = math.min(13, (_mw * 1.45).round());
  late final int _gw = _mw * 2 + 1, _gh = _mh * 2 + 1;
  late final List<List<bool>> _wall = List.generate(
    _gh,
    (_) => List.filled(_gw, true),
  );
  late final List<List<int>> _floor = List.generate(
    _gh,
    (_) => List.filled(_gw, 0),
  );
  final Map<_C, String> _items = {};
  late final _C _exit = (_gw - 2, _gh - 2);

  // Posiciones en celdas (con decimales mientras se mueven).
  Offset _ovi = const Offset(1, 1);
  List<_C> _path = [];
  double _face = 1;
  Offset _cart = const Offset(1, 1);
  List<_C> _cartPath = [];
  double _cartFace = 1, _cartWait = 4, _cartRepath = 0, _hurt = 0;

  double get _diff => difficulty(widget.ageLevel, widget.startLevel);
  bool get _chaser => widget.startLevel >= 2;

  @override
  void initState() {
    super.initState();
    _carve();
    if (!widget.showIntro) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _carve() {
    final seen = <_C>{};
    final stack = <_C>[(0, 0)];
    seen.add((0, 0));
    _wall[1][1] = false;
    while (stack.isNotEmpty) {
      final (cx, cy) = stack.last;
      final opts = [(1, 0), (-1, 0), (0, 1), (0, -1)]
          .map((d) => (cx + d.$1, cy + d.$2))
          .where(
            (n) =>
                n.$1 >= 0 &&
                n.$1 < _mw &&
                n.$2 >= 0 &&
                n.$2 < _mh &&
                !seen.contains(n),
          )
          .toList();
      if (opts.isEmpty) {
        stack.removeLast();
        continue;
      }
      final n = opts[_rnd.nextInt(opts.length)];
      _wall[cy * 2 + 1 + (n.$2 - cy)][cx * 2 + 1 + (n.$1 - cx)] = false;
      _wall[n.$2 * 2 + 1][n.$1 * 2 + 1] = false;
      seen.add(n);
      stack.add(n);
    }
    // Algunos atajos para que no sea un solo camino largo.
    for (var i = 0; i < _mw; i++) {
      final x = 1 + _rnd.nextInt(_gw - 2), y = 1 + _rnd.nextInt(_gh - 2);
      if ((x + y).isOdd) _wall[y][x] = false;
    }
    for (var y = 0; y < _gh; y++) {
      for (var x = 0; x < _gw; x++) {
        _floor[y][x] = _rnd.nextDouble() < 0.15 ? 1 : 0;
      }
    }
    final open = <_C>[
      for (var y = 1; y < _gh - 1; y++)
        for (var x = 1; x < _gw - 1; x++)
          if (!_wall[y][x] && (x, y) != (1, 1) && (x, y) != _exit) (x, y),
    ]..shuffle(_rnd);
    for (var i = 0; i < math.min(open.length, 4 + _mw ~/ 2); i++) {
      _items[open[i]] = i % 3 == 0 ? 'lab-jarra' : 'lab-espiga';
    }
  }

  void _start() {
    setState(() {
      _intro = false;
      _banner = _chaser
          ? '¡Sal antes que el carro te alcance!'
          : '¡Busca la salida!';
      _bannerT = 1.6;
    });
    _ticker.start();
  }

  List<_C> _bfs(_C from, _C to) {
    final prev = <_C, _C>{};
    final q = Queue<_C>()..add(from);
    final seen = <_C>{from};
    while (q.isNotEmpty) {
      final c = q.removeFirst();
      if (c == to) break;
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final n = (c.$1 + d.$1, c.$2 + d.$2);
        if (n.$1 < 0 || n.$2 < 0 || n.$1 >= _gw || n.$2 >= _gh) continue;
        if (_wall[n.$2][n.$1] || seen.contains(n)) continue;
        seen.add(n);
        prev[n] = c;
        q.add(n);
      }
    }
    if (!seen.contains(to)) return [];
    final path = <_C>[];
    var c = to;
    while (c != from) {
      path.add(c);
      c = prev[c]!;
    }
    return path.reversed.toList();
  }

  _C _cell(Offset p) => (p.dx.round(), p.dy.round());

  void _tapAt(Offset local, double tile) {
    if (_over || _intro) return;
    var t = (local.dx ~/ tile, local.dy ~/ tile);
    if (t.$1 < 0 || t.$2 < 0 || t.$1 >= _gw || t.$2 >= _gh) return;
    if (_wall[t.$2][t.$1]) {
      // Busca el camino libre más cercano al toque.
      _C? best;
      var bd = 99.0;
      for (
        var y = math.max(0, t.$2 - 2);
        y <= math.min(_gh - 1, t.$2 + 2);
        y++
      ) {
        for (
          var x = math.max(0, t.$1 - 2);
          x <= math.min(_gw - 1, t.$1 + 2);
          x++
        ) {
          if (_wall[y][x]) continue;
          final d = math.sqrt(math.pow(x - t.$1, 2) + math.pow(y - t.$2, 2));
          if (d < bd) {
            bd = d;
            best = (x, y);
          }
        }
      }
      if (best == null) return;
      t = best;
    }
    _path = _bfs(_cell(_ovi), t);
  }

  Offset _walk(
    Offset pos,
    List<_C> path,
    double speed,
    double dt,
    void Function(double) face,
  ) {
    var p = pos;
    var left = speed * dt;
    while (left > 0 && path.isNotEmpty) {
      final target = Offset(path.first.$1.toDouble(), path.first.$2.toDouble());
      final d = target - p;
      if (d.dx.abs() > 0.01) face(d.dx > 0 ? 1 : -1);
      if (d.distance <= left) {
        p = target;
        left -= d.distance;
        path.removeAt(0);
      } else {
        p += d / d.distance * left;
        left = 0;
      }
    }
    return p;
  }

  void _tick(Duration now) {
    final dt = math.min(0.033, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_over || dt <= 0) return;
    _clock += dt;
    _bannerT = math.max(0, _bannerT - dt);
    _hurt = math.max(0, _hurt - dt);

    _ovi = _walk(_ovi, _path, 4.2, dt, (f) => _face = f);
    final here = _cell(_ovi);
    final it = _items.remove(here);
    if (it != null) _espigas += it == 'lab-jarra' ? 2 : 1;
    if (here == _exit) return _end(true);

    if (_chaser) {
      _cartWait -= dt;
      if (_cartWait <= 0) {
        _cartRepath -= dt;
        if (_cartRepath <= 0 || _cartPath.isEmpty) {
          _cartPath = _bfs(_cell(_cart), here);
          _cartRepath = 0.6;
        }
        _cart = _walk(_cart, _cartPath, 2.2 * _diff, dt, (f) => _cartFace = f);
        if ((_cart - _ovi).distance < 0.6 && _hurt <= 0) {
          _hearts--;
          _hurt = 1.5;
          _cart = const Offset(1, 1);
          _cartPath = [];
          _cartWait = 3;
          _banner = '¡Te alcanzó! El carro vuelve atrás.';
          _bannerT = 1.2;
          if (_hearts <= 0) return _end(false);
        }
      }
    }
    setState(() {});
  }

  void _end(bool won) {
    if (_over) return;
    _over = true;
    _ticker.stop();
    _banner = won ? '¡Saliste del laberinto!' : '¡Casi sales!';
    _bannerT = 3;
    setState(() {});
    final stars = won ? (_hearts == 3 ? 3 : 2) : 0;
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) {
        widget.onRun(
          stars,
          level: won ? widget.startLevel + 1 : widget.startLevel,
          espigas: _espigas,
          talentos: won ? 1 : 0,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.maybeOf(context)?.mascot?.characterId ?? 'ovejita';
    if (_intro) {
      return GameIntro(
        title: 'La salida de Egipto',
        reference: 'Éxodo 13:17-22; 14',
        story:
            'Dios sacó a su pueblo de Egipto y lo guiaba de día con una nube y '
            'de noche con fuego. ¡Guía a tu ovejita por el laberinto hasta la '
            'salida! Cuidado con el carro del faraón.',
        level: widget.startLevel,
        art: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            MascotAvatar(characterId: c, mood: MascotMood.thinking, size: 120),
            spr('lab-carro', h: 70),
          ],
        ),
        tips: const [
          (
            Icons.touch_app_rounded,
            'Toca un lugar y tu ovejita corre hasta ahí.',
          ),
          (Icons.door_front_door_rounded, 'Llega a la salida con luz.'),
          (Icons.local_drink_rounded, 'Junta jarras y espigas en el camino.'),
          (
            Icons.warning_amber_rounded,
            'Desde el nivel 2 te persigue un carro.',
          ),
        ],
        onStart: _start,
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          child: Row(
            children: [
              HeartsChip(_hearts),
              const Spacer(),
              HudChip(icon: spr('lab-espiga'), text: '$_espigas'),
              const SizedBox(width: 6),
              HudChip(
                icon: const Icon(Icons.flag_rounded, size: 20),
                text: '${widget.startLevel}',
                width: 64,
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final tile = math
                  .min(box.maxWidth / _gw, box.maxHeight / _gh)
                  .floorToDouble();
              final frame = (_clock * 9).floor().isEven;
              final moving = _path.isNotEmpty;
              return Center(
                child: GestureDetector(
                  onTapDown: (d) => _tapAt(d.localPosition, tile),
                  onPanUpdate: (d) => _tapAt(d.localPosition, tile),
                  child: SizedBox(
                    width: tile * _gw,
                    height: tile * _gh,
                    child: Stack(
                      children: [
                        for (var y = 0; y < _gh; y++)
                          for (var x = 0; x < _gw; x++)
                            Positioned(
                              left: x * tile,
                              top: y * tile,
                              width: tile + 0.5,
                              height: tile + 0.5,
                              child: spr(
                                _wall[y][x]
                                    ? (_floor[y][x] == 1
                                          ? 'lab-jeroglifico'
                                          : 'lab-pared')
                                    : ((x, y) == _exit
                                          ? 'lab-salida'
                                          : (_floor[y][x] == 1
                                                ? 'lab-piso2'
                                                : 'lab-piso')),
                                fit: BoxFit.fill,
                              ),
                            ),
                        for (final e in _items.entries)
                          Positioned(
                            left: e.key.$1 * tile + tile * 0.15,
                            top:
                                e.key.$2 * tile +
                                tile * 0.1 +
                                math.sin(_clock * 4 + e.key.$1) * 2,
                            width: tile * 0.7,
                            height: tile * 0.7,
                            child: spr(e.value),
                          ),
                        if (_chaser)
                          Positioned(
                            left: _cart.dx * tile - tile * 0.4,
                            top: _cart.dy * tile - tile * 0.2,
                            width: tile * 1.8,
                            height: tile * 1.2,
                            child: Opacity(
                              opacity: _cartWait > 0 ? 0.5 : 1,
                              child: Transform.flip(
                                flipX: _cartFace > 0,
                                child: spr('lab-carro'),
                              ),
                            ),
                          ),
                        Positioned(
                          left: _ovi.dx * tile - tile * 0.35,
                          top: _ovi.dy * tile - tile * 0.45,
                          width: tile * 1.7,
                          height: tile * 1.5,
                          child: Opacity(
                            opacity: _hurt > 0 && (_hurt * 10).floor().isEven
                                ? 0.35
                                : 1,
                            child: Transform.flip(
                              flipX: _face < 0,
                              child: Image.asset(
                                'assets/juegos/carrera/$c/${moving && frame ? 'correr-2' : 'correr-1'}.png',
                                gaplessPlayback: true,
                              ),
                            ),
                          ),
                        ),
                        if (_bannerT > 0 && _banner != null)
                          GameBanner(_banner!),
                      ],
                    ),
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
