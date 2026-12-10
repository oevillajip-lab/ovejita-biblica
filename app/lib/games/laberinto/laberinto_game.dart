import 'dart:async';

import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../features/mascot/mascot_avatar.dart';
import '../comun/game_kit.dart';
import '../comun/marcador.dart';
import '../../core/sound/sonidos.dart';
import '../comun/side_sheep.dart';
import '../../core/sound/vibrar.dart';
import '../../core/interfaz/interfaz.dart';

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
    this.semilla,
    this.onDesafio,
  });

  final int ageLevel;
  final int startLevel;
  final RunFinished onRun;
  final bool showIntro;

  /// Desafío: los dos jugadores reciben el mismo laberinto.
  final int? semilla;

  /// Desafío: al terminar se manda la marca (tiempo) en lugar del premio.
  final DesafioTerminado? onDesafio;

  @override
  State<LaberintoGame> createState() => _LaberintoGameState();
}

typedef _C = (int, int);

class _LaberintoGameState extends State<LaberintoGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  late final _rnd = math.Random(widget.semilla);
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
  _C _dir = (0, 0);
  _C? _next;
  double _face = 1, _hurt = 0;
  // El camino se va cerrando desde la entrada: hay que apurarse.
  late final Map<_C, int> _dist = _distances();
  double _closeD = -4;

  double get _closeSpeed =>
      (0.9 + widget.startLevel * 0.08) * (widget.ageLevel == 0 ? 0.7 : 1.0);

  Map<_C, int> _distances() {
    final d = <_C, int>{(1, 1): 0};
    final q = Queue<_C>()..add((1, 1));
    while (q.isNotEmpty) {
      final c = q.removeFirst();
      for (final m in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final n = (c.$1 + m.$1, c.$2 + m.$2);
        if (n.$1 < 0 || n.$2 < 0 || n.$1 >= _gw || n.$2 >= _gh) continue;
        if (_wall[n.$2][n.$1] || d.containsKey(n)) continue;
        d[n] = d[c]! + 1;
        q.add(n);
      }
    }
    return d;
  }

  bool _closed(_C c) => (_dist[c] ?? 999) < _closeD;
  bool _free(_C c) =>
      c.$1 >= 0 &&
      c.$2 >= 0 &&
      c.$1 < _gw &&
      c.$2 < _gh &&
      !_wall[c.$2][c.$1] &&
      !_closed(c);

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
      _banner = Interfaz.t(
        'laberinto.laberinto_game.busca_la_salida_el_camino_se',
        '¡Busca la salida! El camino se cierra detrás de ti.',
      );
      _bannerT = 1.6;
    });
    _ticker.start();
  }

  _C _cell(Offset p) => (p.dx.round(), p.dy.round());

  /// Toca hacia un lado de la ovejita: camina en esa dirección hasta que el
  /// camino se termina (no dobla sola).
  void _tapAt(Offset local, double tile) {
    if (_over || _intro) return;
    final d = Offset(local.dx / tile, local.dy / tile) - _ovi;
    if (d.distance < 0.4) return;
    _setDir(
      d.dx.abs() > d.dy.abs() ? (d.dx > 0 ? 1 : -1, 0) : (0, d.dy > 0 ? 1 : -1),
    );
  }

  /// Dirección del botón mantenido (null = suelto). Con botones, la
  /// ovejita camina mientras se aprieta y se detiene al soltar.
  _C? _held;
  bool _auto = false;

  void _hold(_C? d) {
    if (_over || _intro) return;
    _held = d;
    _auto = false;
    if (d != null) _setDir(d, auto: false);
  }

  void _setDir(_C d, {bool auto = true}) {
    _auto = auto;
    _dir = d;
    if (d.$1 != 0) _face = d.$1.toDouble();
    if (_next == null) {
      final here = _cell(_ovi);
      final n = (here.$1 + d.$1, here.$2 + d.$2);
      if (_free(n)) _next = n;
    }
  }

  void _tick(Duration now) {
    final dt = math.min(0.033, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_over || dt <= 0) return;
    _clock += dt;
    _bannerT = math.max(0, _bannerT - dt);
    _hurt = math.max(0, _hurt - dt);

    // Avanza celda por celda en la dirección elegida.
    var left = 4.5 * dt;
    while (left > 0 && _next != null) {
      final t = Offset(_next!.$1.toDouble(), _next!.$2.toDouble());
      final m = t - _ovi;
      if (m.distance <= left) {
        _ovi = t;
        left -= m.distance;
        if (!_auto) {
          if (_held == null) {
            _next = null;
            break;
          }
          _dir = _held!;
          if (_dir.$1 != 0) _face = _dir.$1.toDouble();
        }
        final n = (_next!.$1 + _dir.$1, _next!.$2 + _dir.$2);
        _next = _free(n) ? n : null;
      } else {
        _ovi += m / m.distance * left;
        left = 0;
      }
    }
    if (_next == null && _held != null) _setDir(_held!, auto: false);
    final here = _cell(_ovi);
    final it = _items.remove(here);
    if (it != null) {
      _espigas += it == 'lab-jarra' ? 2 : 1;
      Marcador.instancia.sumar('espiga', it == 'lab-jarra' ? 2 : 1);
      unawaited(Sonidos.instance.tocar('espiga'));
    }
    if (here == _exit) return _end(true);

    _closeD += _closeSpeed * dt;
    if (_closed(here) && _hurt <= 0) {
      Vibrar.golpe();
      _hearts--;
      _hurt = 1.5;
      _closeD = (_dist[here] ?? 0) - 5.0;
      _banner = Interfaz.t(
        'laberinto.laberinto_game.apurate_el_camino_se_cierra',
        '¡Apúrate! El camino se cierra.',
      );
      _bannerT = 1.2;
      if (_hearts <= 0) return _end(false);
    }
    setState(() {});
  }

  void _end(bool won) {
    if (_over) return;
    _over = true;
    _ticker.stop();
    if (won) Marcador.instancia.sumar('salida');
    _banner = won
        ? Interfaz.t(
            'laberinto.laberinto_game.saliste_del_laberinto',
            '¡Saliste del laberinto!',
          )
        : Interfaz.t('laberinto.laberinto_game.casi_sales', '¡Casi sales!');
    _bannerT = 3;
    setState(() {});
    final stars = won ? (_hearts == 3 ? 3 : 2) : 0;
    final marca = MarcaDesafio(
      ms: (_clock * 1000).round(),
      extra: _hearts,
      completo: won,
      datos: {'espigas': _espigas},
    );
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      final desafio = widget.onDesafio;
      if (desafio != null) {
        desafio(marca);
      } else {
        widget.onRun(
          stars,
          level: won ? widget.startLevel + 1 : widget.startLevel,
          espigas: _espigas,
          talentos: won ? 1 : 0,
          datos: {'espigas': _espigas},
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.maybeOf(context)?.mascot?.characterId ?? 'ovejita';
    if (_intro) {
      return GameIntro(
        title: Interfaz.t(
          'laberinto.laberinto_game.la_salida_de_egipto',
          'La salida de Egipto',
        ),
        reference: Interfaz.t(
          'laberinto.laberinto_game.exodo_13_17_22_14',
          'Éxodo 13:17-22; 14',
        ),
        story: Interfaz.t(
          'laberinto.laberinto_game.dios_saco_a_su_pueblo_de',
          'Dios sacó a su pueblo de Egipto y lo guiaba de día con una nube y de noche con fuego. ¡Guía a tu ovejita por el laberinto hasta la salida! Cuidado con el carro del faraón.',
        ),
        level: widget.startLevel,
        art: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            MascotAvatar(characterId: c, mood: MascotMood.thinking, size: 120),
          ],
        ),
        tips: [
          (
            Icons.gamepad_rounded,
            Interfaz.t(
              'laberinto.laberinto_game.manten_apretada_una_flecha_para_caminar',
              'Mantén apretada una flecha para caminar; suéltala para parar.',
            ),
          ),
          (
            Icons.door_front_door_rounded,
            Interfaz.t(
              'laberinto.laberinto_game.llega_a_la_salida_con_luz',
              'Llega a la salida con luz.',
            ),
          ),
          (
            Icons.local_drink_rounded,
            Interfaz.t(
              'laberinto.laberinto_game.junta_jarras_y_espigas_en_el',
              'Junta jarras y espigas en el camino.',
            ),
          ),
          (
            Icons.warning_amber_rounded,
            Interfaz.t(
              'laberinto.laberinto_game.desde_el_nivel_2_te_persigue',
              'Desde el nivel 2 te persigue un carro.',
            ),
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
              // En un desafío se ve el tiempo; si no, el nivel.
              if (widget.onDesafio != null)
                HudChip(
                  icon: const Icon(Icons.timer_rounded, size: 20),
                  text: relojTexto(_clock),
                  width: 84,
                )
              else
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
              final moving = _next != null;
              return Align(
                alignment: Alignment.topCenter,
                child: GestureDetector(
                  onTapDown: (d) => _tapAt(d.localPosition, tile),
                  onPanEnd: (d) {
                    final v = d.velocity.pixelsPerSecond;
                    if (v.distance < 100) return;
                    _setDir(
                      v.dx.abs() > v.dy.abs()
                          ? (v.dx > 0 ? 1 : -1, 0)
                          : (0, v.dy > 0 ? 1 : -1),
                    );
                  },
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
                        Positioned(
                          left: _ovi.dx * tile - tile * 0.35,
                          top: _ovi.dy * tile - tile * 0.45,
                          width: tile * 1.7,
                          height: tile * 1.5,
                          child: Opacity(
                            opacity: _hurt > 0 && (_hurt * 10).floor().isEven
                                ? 0.35
                                : 1,
                            child: SideSheep(
                              characterId: c,
                              t: _clock,
                              pose: moving ? SidePose.run : SidePose.idle,
                              faceRight: _face >= 0,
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
        // Cruceta grande: mantener apretado camina, soltar se detiene.
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 6, 0, 14),
          child: SizedBox(
            width: 230,
            height: 200,
            child: Stack(
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: _pad(Icons.arrow_upward_rounded, (0, -1)),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: _pad(Icons.arrow_downward_rounded, (0, 1)),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _pad(Icons.arrow_back_rounded, (-1, 0)),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: _pad(Icons.arrow_forward_rounded, (1, 0)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _pad(IconData icon, _C d) => HoldButton(
    icon: icon,
    size: 72,
    color: const Color(0xFFD08A3C),
    onDown: () => _hold(d),
    onUp: () {
      if (_held == d) _hold(null);
    },
  );
}
