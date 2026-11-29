import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_scope.dart';
import '../../../core/mascot/mascot_mood.dart';
import '../../mascot/mascot_avatar.dart';
import 'game_kit.dart';
import 'rig_puppet.dart';

/// La ovejita corredora (de espaldas, 3 carriles, tipo Subway Surfers).
/// El camino es una sola imagen fija; lo que da la sensación de avanzar son
/// los objetos que nacen en el horizonte y se agrandan al acercarse.
class CorredoraGame extends StatefulWidget {
  const CorredoraGame({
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
  State<CorredoraGame> createState() => _CorredoraGameState();
}

enum _K { low, solid, caja, datiles, talento, lampara, side }

class _Obj {
  _Obj(this.kind, this.img, this.lane);
  final _K kind;
  final String img;
  final double lane;
  double t = 0;
  bool gone = false;
}

class _Fx {
  _Fx(this.img, this.pos, this.vel, this.size);
  final String img;
  Offset pos, vel;
  double size, age = 0;
}

const _y0 = 0.44; // horizonte (fracción del alto)
const _playerT = 0.87;

class _CorredoraGameState extends State<CorredoraGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _rnd = math.Random();
  RigLibrary? _lib;
  Size _size = Size.zero;
  Duration _last = Duration.zero;

  bool _intro = true;
  bool _over = false;
  double _clock = 0;
  double _dist = 0;
  int _hearts = 3;
  int _espigas = 0, _talentos = 0, _lamps = 0;
  late int _level = widget.startLevel;
  int _levelsDone = 0;
  String? _banner;
  double _bannerT = 0;

  double _lane = 0, _laneTarget = 0;
  double _jumpT = -1; // <0 en el suelo
  double _hurt = 0;
  double _shootT = -1, _shootLane = 0;
  double _spawnIn = 1, _sideIn = 0.3;
  final List<_Obj> _objs = [];
  final List<_Fx> _fx = [];

  double get _speed => 0.42 * difficulty(widget.ageLevel, _level);
  int get _scene => (_level - 1) % 4; // día, tarde, noche, lluvia

  @override
  void initState() {
    super.initState();
    final ready = RigLibrary.ready('assets/juegos/honda');
    if (ready != null) {
      _lib = ready;
      if (!widget.showIntro) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _start());
      }
      return;
    }
    RigLibrary.load('assets/juegos/honda').then((l) {
      if (!mounted) return;
      setState(() => _lib = l);
      if (!widget.showIntro) _start();
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _start() {
    setState(() {
      _intro = false;
      _banner = '¡A correr! Nivel $_level';
      _bannerT = 1.5;
    });
    _ticker.start();
  }

  // ------------------------------------------------------------- control
  void _swipe(Offset v) {
    if (_over || _intro) return;
    if (v.dx.abs() > v.dy.abs()) {
      _laneTarget = (_laneTarget + (v.dx > 0 ? 1 : -1)).clamp(-1, 1);
    } else if (v.dy < 0 && _jumpT < 0) {
      _jumpT = 0;
    }
  }

  void _shoot() {
    if (_over || _intro || _shootT >= 0) return;
    _shootT = 0;
    _shootLane = _laneTarget;
  }

  // ------------------------------------------------------------- bucle
  double _yOf(double t) => _y0 + (1 - _y0) * t * t;

  void _tick(Duration now) {
    final dt = math.min(0.033, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_over || _size == Size.zero || dt <= 0) return;
    _clock += dt;
    _bannerT = math.max(0, _bannerT - dt);
    _hurt = math.max(0, _hurt - dt);
    _lane += (_laneTarget - _lane) * math.min(1, dt * 12);
    if (_jumpT >= 0) {
      _jumpT += dt / 0.7;
      if (_jumpT >= 1) _jumpT = -1;
    }
    final adv = _speed * dt;
    _dist += adv;
    if (_dist > 6) {
      _dist = 0;
      _level++;
      _levelsDone++;
      _banner = 'Nivel $_level';
      _bannerT = 1.4;
    }

    // Aparecen objetos en el horizonte.
    _spawnIn -= dt;
    if (_spawnIn <= 0) {
      _spawnRow();
      _spawnIn = (1.25 / difficulty(widget.ageLevel, _level)).clamp(0.55, 1.4);
    }
    _sideIn -= dt;
    if (_sideIn <= 0) {
      const props = [
        'palmera',
        'tinaja',
        'arbusto',
        'arbusto-flores',
        'barril',
        'sacos',
      ];
      for (final side in [-1.75, 1.75]) {
        _objs.add(_Obj(_K.side, props[_rnd.nextInt(props.length)], side));
      }
      _sideIn = 0.9;
    }

    // Avanzan (se acercan).
    for (final o in _objs) {
      o.t += adv * (0.6 + o.t);
      if (o.kind != _K.side &&
          !o.gone &&
          (o.t - _playerT).abs() < 0.04 &&
          (o.lane - _laneTarget).abs() < 0.5) {
        _touch(o);
      }
    }
    _objs.removeWhere((o) => o.t > 1.15 || o.gone);

    // Piedra de la honda: viaja hacia el horizonte por su carril.
    if (_shootT >= 0) {
      _shootT += dt * 1.6;
      final st = _playerT - _shootT;
      for (final o in _objs) {
        if (o.kind == _K.caja &&
            !o.gone &&
            (o.lane - _shootLane).abs() < 0.5 &&
            (o.t - st).abs() < 0.06) {
          _breakBox(o);
          _shootT = -1;
          break;
        }
      }
      if (_shootT > _playerT) _shootT = -1;
    }

    for (final f in _fx) {
      f.age += dt;
      f.vel += Offset(0, 900 * dt);
      f.pos += f.vel * dt;
    }
    _fx.removeWhere((f) => f.age > 1);
    setState(() {});
  }

  void _spawnRow() {
    final lanes = [-1.0, 0.0, 1.0]..shuffle(_rnd);
    final blocked = 1 + (_level > 3 && _rnd.nextDouble() < 0.4 ? 1 : 0);
    for (var i = 0; i < blocked; i++) {
      final r = _rnd.nextDouble();
      if (r < 0.35) {
        _objs.add(_Obj(_K.low, _rnd.nextBool() ? 'cerca' : 'tronco', lanes[i]));
      } else if (r < 0.8) {
        const solid = ['carreta', 'tinajas', 'roca', 'roca2'];
        _objs.add(_Obj(_K.solid, solid[_rnd.nextInt(solid.length)], lanes[i]));
      } else {
        _objs.add(_Obj(_K.caja, 'caja', lanes[i]));
      }
    }
    // Premios en un carril libre.
    final free = lanes[2];
    final r = _rnd.nextDouble();
    if (r < 0.012) {
      _objs.add(_Obj(_K.lampara, 'lampara', free));
    } else if (r < 0.1) {
      _objs.add(_Obj(_K.talento, 'talento', free));
    } else if (r < 0.65) {
      _objs.add(_Obj(_K.datiles, 'datiles', free));
    }
  }

  void _touch(_Obj o) {
    switch (o.kind) {
      case _K.datiles:
        _espigas++;
        o.gone = true;
      case _K.talento:
        _talentos++;
        o.gone = true;
      case _K.lampara:
        _lamps++;
        o.gone = true;
      case _K.low:
        if (_jumpT >= 0.15 && _jumpT <= 0.85) return;
        _hit(o);
      case _K.solid:
      case _K.caja:
        _hit(o);
      case _K.side:
        break;
    }
  }

  void _hit(_Obj o) {
    o.gone = true;
    if (_hurt > 0) return;
    _hearts--;
    _hurt = 1.2;
    if (_hearts <= 0) _end();
  }

  void _breakBox(_Obj o) {
    o.gone = true;
    final y = _yOf(o.t) * _size.height;
    final x = (0.5 + o.lane * (_yOf(o.t) - _y0)) * _size.width;
    for (var k = 0; k < 4; k++) {
      _fx.add(
        _Fx(
          k == 0 ? 'caja-rota' : 'astilla-${'abc'[k - 1]}',
          Offset(x, y),
          Offset(
            (_rnd.nextDouble() - 0.5) * 300,
            -200 - _rnd.nextDouble() * 200,
          ),
          _size.width * (k == 0 ? 0.14 : 0.05),
        ),
      );
    }
    // Las cajas tienen premio.
    if (_rnd.nextDouble() < 0.3) {
      _talentos++;
      _banner = '¡Un talento!';
    } else {
      _espigas += 2;
      _banner = '¡+2 espigas!';
    }
    _bannerT = 0.8;
  }

  void _end() {
    if (_over) return;
    _over = true;
    _ticker.stop();
    _banner = '¡Llegaste al nivel $_level!';
    _bannerT = 3;
    setState(() {});
    final stars = _levelsDone >= 3 ? 3 : _levelsDone;
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) {
        widget.onRun(
          stars,
          level: _level,
          espigas: _espigas,
          talentos: _talentos,
          lamps: _lamps,
        );
      }
    });
  }

  // ------------------------------------------------------------- dibujo
  Widget _obj(_Obj o) {
    final y = _yOf(o.t);
    final k = (y - _y0) / (1 - _y0);
    final w = _size.width;
    final base = switch (o.kind) {
      _K.side => 0.36,
      _K.solid => 0.34,
      _K.low => 0.34,
      _K.caja => 0.24,
      _ => 0.16,
    };
    final size = w * base * k;
    final x = (0.5 + o.lane * (y - _y0)) * w;
    final img = o.kind == _K.lampara
        ? Image.asset('assets/juegos/objetos/lampara.png', fit: BoxFit.contain)
        : spr(o.img);
    final bob = o.kind.index >= _K.datiles.index && o.kind != _K.side
        ? math.sin(_clock * 6 + o.lane) * size * 0.08
        : 0.0;
    return Positioned(
      left: x - size / 2,
      top: y * _size.height - size + bob,
      width: size,
      height: size,
      child: img,
    );
  }

  @override
  Widget build(BuildContext context) {
    final lib = _lib;
    if (lib == null) return const Center(child: CircularProgressIndicator());
    final c = AppScope.maybeOf(context)?.mascot?.characterId ?? 'ovejita';
    if (_intro) {
      return GameIntro(
        title: 'Camino a Jerusalén',
        reference: 'Lucas 2:41-42',
        story:
            'Cada año la familia de Jesús viajaba a Jerusalén para la fiesta. '
            '¡Tu ovejita también va! Corre por el camino, junta dátiles y '
            'talentos, y esquiva todo lo que encuentres.',
        background: '$mundo/fondo-camino.jpg',
        level: widget.startLevel,
        art: MascotAvatar(characterId: c, mood: MascotMood.greeting, size: 150),
        tips: const [
          (
            Icons.swipe_rounded,
            'Desliza a los costados para cambiar de carril.',
          ),
          (
            Icons.north_rounded,
            'Desliza hacia arriba para saltar cercas y troncos.',
          ),
          (
            Icons.touch_app_rounded,
            'Toca para tirar una piedra y romper las cajas.',
          ),
          (
            Icons.favorite_rounded,
            'Tienes 3 corazones. ¡Cada nivel es más rápido!',
          ),
        ],
        onStart: _start,
      );
    }
    final night = switch (_scene) {
      1 => 0.25,
      2 => 0.6,
      3 => 0.35,
      _ => 0.0,
    };
    return LayoutBuilder(
      builder: (context, box) {
        _size = Size(box.maxWidth, box.maxHeight);
        final w = _size.width, h = _size.height;
        final playerH = h * 0.24;
        final px = (0.5 + _lane * (_yOf(_playerT) - _y0)) * w;
        final jump = _jumpT >= 0 ? math.sin(_jumpT * math.pi) * h * 0.12 : 0.0;
        final step = math.sin(_clock * 16) * 0.35;
        final objs = [..._objs]..sort((a, b) => a.t.compareTo(b.t));
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanEnd: (d) => _swipe(d.velocity.pixelsPerSecond),
          onTap: _shoot,
          child: ClipRect(
            child: Stack(
              children: [
                Positioned.fill(
                  child: ColorFiltered(
                    colorFilter: ColorFilter.mode(
                      Color.lerp(
                        Colors.transparent,
                        const Color(0xFF1B2A55),
                        night,
                      )!.withValues(alpha: night),
                      BlendMode.srcATop,
                    ),
                    child: Image.asset(
                      '$mundo/fondo-camino.jpg',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                // Marcas del camino que pasan (sensación de velocidad).
                Positioned.fill(
                  child: CustomPaint(painter: _RoadMarks(_clock * _speed * 6)),
                ),
                for (final o in objs.where((o) => o.t < _playerT)) _obj(o),
                // Piedra lanzada.
                if (_shootT >= 0)
                  Builder(
                    builder: (_) {
                      final t = _playerT - _shootT;
                      final y = _yOf(t);
                      final s = w * 0.07 * ((y - _y0) / (1 - _y0)) + 6;
                      return Positioned(
                        left: (0.5 + _shootLane * (y - _y0)) * w - s / 2,
                        top: y * h - s - playerH * 0.6,
                        width: s,
                        height: s,
                        child: spr('ovi-piedra', dir: 'assets/juegos/honda'),
                      );
                    },
                  ),
                // Ovejita de espaldas.
                Positioned(
                  left: px - playerH * 0.36,
                  top: _yOf(_playerT) * h - playerH - jump,
                  width: playerH * 0.72,
                  height: playerH,
                  child: Opacity(
                    opacity: _hurt > 0 && (_hurt * 10).floor().isEven
                        ? 0.35
                        : 1,
                    child: RigPuppet(
                      library: lib,
                      rig: 'ovi',
                      height: playerH,
                      poses: {
                        'pierna-izq': RigPose(rot: _jumpT >= 0 ? 0.4 : step),
                        'pierna-der': RigPose(rot: _jumpT >= 0 ? -0.4 : -step),
                        'cola': RigPose(rot: math.sin(_clock * 12) * 0.3),
                        'brazo-izq': RigPose(rot: step * 0.4),
                        'brazo-der': RigPose(rot: -step * 0.4),
                        'honda': RigPose(
                          dy: _shootT >= 0 && _shootT < 0.15 ? 50 : 0,
                        ),
                      },
                    ),
                  ),
                ),
                for (final o in objs.where((o) => o.t >= _playerT)) _obj(o),
                for (final f in _fx)
                  Positioned(
                    left: f.pos.dx - f.size / 2,
                    top: f.pos.dy - f.size / 2,
                    width: f.size,
                    height: f.size,
                    child: Opacity(
                      opacity: (1 - f.age).clamp(0.0, 1.0),
                      child: spr(f.img),
                    ),
                  ),
                if (_scene == 3) Positioned.fill(child: RainLayer(t: _clock)),
                Positioned(
                  left: 8,
                  right: 8,
                  top: 8,
                  child: Row(
                    children: [
                      HeartsChip(_hearts),
                      const Spacer(),
                      HudChip(icon: spr('datiles'), text: '$_espigas'),
                      const SizedBox(width: 6),
                      HudChip(icon: spr('talento'), text: '$_talentos'),
                    ],
                  ),
                ),
                Positioned(
                  left: 8,
                  top: 48,
                  child: HudChip(
                    icon: const Icon(Icons.flag_rounded, size: 20),
                    text: '$_level',
                    width: 64,
                  ),
                ),
                if (_bannerT > 0 && _banner != null) GameBanner(_banner!),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Rayitas de polvo en los bordes del camino que bajan con la velocidad.
class _RoadMarks extends CustomPainter {
  _RoadMarks(this.phase);
  final double phase;

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = const Color(0x55FFFFFF)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final t = ((i / 8) + phase) % 1.0;
      final y = _y0 + (1 - _y0) * t * t;
      final k = (y - _y0);
      for (final lane in [-0.5, 0.5]) {
        final x = (0.5 + lane * k) * s.width;
        c.drawLine(
          Offset(x, y * s.height),
          Offset(x, y * s.height + 6 + 20 * k),
          p,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RoadMarks old) => true;
}
