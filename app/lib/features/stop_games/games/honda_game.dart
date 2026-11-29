import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_scope.dart';
import '../../../core/mascot/mascot_mood.dart';
import '../../mascot/mascot_avatar.dart';
import 'game_common.dart';
import 'game_kit.dart';
import 'rig_puppet.dart';

const _dir = 'assets/juegos/honda';

/// La honda de David (1 Samuel 17), tipo Arkanoid.
///
/// La ovejita, de espaldas abajo, se mueve arrastrando el dedo y tira la
/// piedra con la honda al tocar. La piedra rebota, rompe la muralla y tiene
/// que alcanzar a Goliat, que camina arriba, salta, tira rocas y se cubre con
/// el escudo. Tres niveles por partida; 3 corazones.
class HondaGame extends StatefulWidget {
  const HondaGame({
    super.key,
    required this.level,
    required this.onFinish,
    this.showIntro = true,
    this.startLevel = 1,
    this.stoneTier = 0,
    this.onRun,
  });

  /// Nivel en el que empieza (minijuego con niveles sin fin).
  final int startLevel;

  /// Mejora de la piedra comprada con Talentos (0 a 4).
  final int stoneTier;

  /// Si está, se usa en lugar de [onFinish] (minijuego con niveles).
  final RunFinished? onRun;

  /// Muestra la historia y cómo se juega antes de empezar.
  final bool showIntro;

  /// 0: 3 a 6 años · 1: 7 a 11 · 2: jóvenes · 3: adultos.
  final int level;
  final GameFinished onFinish;

  @override
  State<HondaGame> createState() => _HondaGameState();
}

class _Brick {
  _Brick(this.rect, this.mat, this.hits, {this.heart = false}) : maxHits = hits;
  final Rect rect;
  final String mat;
  final int maxHits;
  int hits;
  final bool heart;

  String get image {
    if (heart) return 'bloque-corazon';
    if (mat == 'bronce') return 'bloque-bronce-agrietado';
    return hits < maxHits ? 'bloque-$mat-agrietado' : 'bloque-$mat-entero';
  }
}

/// Pedacito que vuela y se desvanece (escombro, polvo, premio que cae).
class _Bit {
  _Bit(
    this.img,
    this.pos,
    this.vel,
    this.size, {
    this.spin = 0,
    this.life = 1.2,
    this.gravity = 900,
    this.grow = 0,
    this.prize,
  });
  final String img;
  Offset pos, vel;
  double size, spin, angle = 0, life, age = 0;
  final double gravity, grow;

  /// 'espiga' o 'corazon' si se puede atrapar.
  final String? prize;
}

enum _GAction { walk, throwRock, shield, jump, hurt, fall }

class _HondaGameState extends State<HondaGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _rnd = math.Random();
  RigLibrary? _lib;
  Size _size = Size.zero;
  Duration _last = Duration.zero;

  // Partida.
  bool _intro = true;
  late int _stage = widget.startLevel;
  int get _lastStage => widget.startLevel + 2;
  bool get _boss => _stage % 5 == 0;
  int get _damage => 1 + widget.stoneTier ~/ 2;
  double get _stoneK => 1 + 0.22 * widget.stoneTier;
  int _hearts = 3;
  int _wins = 0;
  int _espigas = 0;
  double _clock = 0;
  String? _banner;
  double _bannerT = 0;
  bool _over = false;

  // Ovejita.
  double _ovi = 0.5, _oviTarget = 0.5, _oviVel = 0, _walk = 0, _flash = 0;

  // Piedra.
  final List<Offset> _stones = [];
  double _cool = 0, _pull = 0;
  double _entry = 0; // animación de entrada (saluda, gira, saca la honda)
  bool _warned = false;
  static const _entryLen = 2.4;

  // Muralla y efectos.
  final List<_Brick> _bricks = [];
  final List<_Bit> _bits = [];
  final List<_Bit> _rocks = [];

  // Goliat.
  double _gx = 0.5, _gDir = 1, _gy = 0, _gVy = 0, _gStep = 0, _gRot = 0;
  int _gHp = 3;
  _GAction _g = _GAction.walk;
  double _gT = 0, _gNext = 3;
  String _gFace = 'goliat-cara-enojado';

  double get _speedK => difficulty(widget.level, _stage);

  @override
  void initState() {
    super.initState();
    final ready = RigLibrary.ready(_dir);
    if (ready != null) {
      _lib = ready;
      if (!widget.showIntro) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _start());
      }
      return;
    }
    RigLibrary.load(_dir).then((l) {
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

  double get _w => _size.width;
  double get _h => _size.height;
  double get _platY => _h * 0.2;
  double get _gH => _h * 0.2;
  double get _oviH => _h * 0.22;
  double get _oviTop => _h - _oviH - 6;
  double get _slingY => _oviTop + _oviH * 0.27;
  Rect get _goliatRect {
    final gw = _gH * 0.7;
    return Rect.fromLTWH(_gx * _w - gw / 2, _platY - _gH + _gy, gw, _gH);
  }

  void _buildLevel() {
    _bricks.clear();
    _bits.clear();
    _rocks.clear();
    final l = _stage;
    final mats = [
      if (l >= 6) 'bronce',
      if (l >= 3) 'madera',
      'piedra',
      'arenisca',
      'barro',
    ];
    const hitsFor = {
      'bronce': 4,
      'madera': 2,
      'piedra': 2,
      'arenisca': 1,
      'barro': 1,
    };
    final rows = math.min(7, 2 + (l + 1) ~/ 2);
    const cols = 6;
    final bw = _w / cols, bh = _h * 0.042;
    final top = _platY + _h * 0.035;
    final pattern = l % 4; // 0 lleno, 1 pirámide, 2 zigzag, 3 con huecos
    final cells = <(int, int)>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final keep = switch (pattern) {
          1 => (c - 2.5).abs() <= rows - r - 0.5,
          2 => (r + c).isEven || r == 0,
          3 => !(r.isOdd && (c == 1 || c == 4)),
          _ => true,
        };
        if (keep) cells.add((r, c));
      }
    }
    final heartAt = _rnd.nextInt(cells.length);
    for (var i = 0; i < cells.length; i++) {
      final (r, c) = cells[i];
      final mat = mats[r % mats.length];
      _bricks.add(
        _Brick(
          Rect.fromLTWH(c * bw + 2, top + r * (bh + 3), bw - 4, bh),
          mat,
          widget.level == 0 ? 1 : hitsFor[mat]!,
          heart: i == heartAt,
        ),
      );
    }
    _gHp = math.min(9, 2 + l ~/ 2 + (widget.level >= 2 ? 1 : 0));
    if (_boss) _gHp = (_gHp * 1.6).round();
    _gx = 0.5;
    _gy = 0;
    _gVy = 0;
    _gRot = 0;
    _g = _GAction.walk;
    _gFace = 'goliat-cara-enojado';
    _gNext = 2.5;
    _stones.clear();
    _warned = false;
  }

  void _start() {
    setState(() {
      _intro = false;
      _banner = _boss ? '¡Goliat furioso! Nivel $_stage' : 'Nivel $_stage';
      _bannerT = 1.4;
    });
    _ticker.start();
  }

  void _drag(double x) {
    if (_w > 0) _oviTarget = (x / _w).clamp(0.08, 0.92);
  }

  void _shoot() {
    // Una piedra a la vez: hay que alinearse y apuntar.
    if (_over || _intro || _entry < _entryLen || _cool > 0) return;
    if (_stones.isNotEmpty) return;
    if (_g == _GAction.fall) return;
    _cool = (0.42 - widget.stoneTier * 0.04).clamp(0.22, 0.42);
    _pull = 1;
    _stones.add(Offset(_ovi * _w, _slingY - 10));
  }

  void _tick(Duration now) {
    final dt = math.min(0.033, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_over || _size == Size.zero || dt <= 0) return;
    _clock += dt;
    _bannerT = math.max(0, _bannerT - dt);
    _flash = math.max(0, _flash - dt * 2);
    _pull = math.max(0, _pull - dt * 5);
    _cool = math.max(0, _cool - dt);
    if (_entry < _entryLen) {
      _entry += dt;
      setState(() {});
      return;
    }

    // La ovejita sigue al dedo con suavidad.
    final prev = _ovi;
    _ovi += (_oviTarget - _ovi) * math.min(1, dt * 9);
    _oviVel = (_ovi - prev) / dt;
    if (_oviVel.abs() > 0.05) _walk += dt * 14;

    _tickStone(dt);
    if (!_over) _tickGoliat(dt);
    _tickBits(dt);
    setState(() {});
  }

  void _tickStone(double dt) {
    final r = _w * 0.022 * _stoneK;
    final sp = _h * 1.25;
    final gr = _goliatRect;
    final next = <Offset>[];
    for (final st in _stones) {
      final p = st + Offset(0, -sp * dt);
      var used = false;
      for (final b in _bricks) {
        if (b.rect.inflate(r).contains(p)) {
          b.hits -= _damage;
          if (b.hits <= 0) _breakBrick(b);
          _puff(p, 0.4);
          used = true;
          break;
        }
      }
      _bricks.removeWhere((b) => b.hits <= 0);
      if (!used && _g != _GAction.fall && gr.inflate(r).contains(p)) {
        used = true;
        if (_bricks.isNotEmpty || _g == _GAction.shield) {
          _puff(p, 0.6);
          if (!_warned && _bricks.isNotEmpty) {
            _warned = true;
            _banner = '¡Primero rompe toda la muralla!';
            _bannerT = 1.4;
          }
        } else {
          _hitGoliat(p);
        }
      }
      if (!used && p.dy > -20) next.add(p);
    }
    _stones
      ..clear()
      ..addAll(next);
    if (_bricks.isEmpty && !_warned && _g != _GAction.fall) {
      _warned = true;
      _banner = '¡Muralla rota! Ahora, ¡a Goliat!';
      _bannerT = 1.4;
    }
  }

  void _breakBrick(_Brick b) {
    final c = b.rect.center;
    final roto = b.mat == 'bronce'
        ? 'bloque-bronce-agrietado'
        : 'bloque-${b.mat}-roto';
    _bits.add(
      _Bit(
        roto,
        c,
        const Offset(0, -40),
        b.rect.width,
        life: 0.6,
        gravity: 700,
      ),
    );
    final chip = b.mat == 'madera' ? 'astilla' : 'piedrita';
    for (var k = 0; k < 3; k++) {
      _bits.add(
        _Bit(
          '$chip-${1 + _rnd.nextInt(4)}',
          c,
          Offset(
            (_rnd.nextDouble() - 0.5) * 320,
            -120 - _rnd.nextDouble() * 200,
          ),
          b.rect.height * 0.6,
          spin: (_rnd.nextDouble() - 0.5) * 12,
          life: 1,
        ),
      );
    }
    _puff(c, 1);
    if (b.heart) {
      _bits.add(
        _Bit(
          'premio-corazon',
          c,
          const Offset(0, 60),
          b.rect.height * 1.1,
          gravity: 160,
          life: 6,
          prize: 'corazon',
        ),
      );
    } else if (_rnd.nextDouble() < 0.18) {
      _bits.add(
        _Bit(
          'premio-espiga',
          c,
          const Offset(0, 60),
          b.rect.height * 1.2,
          gravity: 160,
          life: 6,
          prize: 'espiga',
        ),
      );
    }
  }

  void _puff(Offset c, double k) {
    _bits.add(
      _Bit(
        'polvo-${1 + _rnd.nextInt(3)}',
        c,
        const Offset(0, -20),
        _w * 0.12 * k,
        life: 0.5,
        gravity: 0,
        grow: 1.6,
      ),
    );
  }

  void _hitGoliat(Offset p) {
    _gHp -= _damage;
    _puff(p, 0.8);
    _gT = 0;
    if (_gHp <= 0) {
      _g = _GAction.fall;
      _gFace = 'goliat-cara-mareado';
      _banner = '¡Goliat quedó mareado!';
      _bannerT = 1.6;
      return;
    }
    _g = _GAction.hurt;
    _gFace = 'goliat-cara-sorpresa';
  }

  void _loseHeart() {
    _hearts--;
    _flash = 1;
    if (_hearts <= 0) _end();
  }

  void _tickGoliat(double dt) {
    _gT += dt;
    final speed = 0.18 * _speedK;
    switch (_g) {
      case _GAction.walk:
        _gx += _gDir * speed * dt;
        _gStep += dt * 9;
        if (_gx < 0.15 || _gx > 0.85) {
          _gDir = -_gDir;
          _gx = _gx.clamp(0.15, 0.85);
        }
        _gNext -= dt;
        if (_gNext <= 0) {
          final roll = _rnd.nextDouble();
          _g = roll < 0.45
              ? _GAction.throwRock
              : (roll < 0.7 ? _GAction.shield : _GAction.jump);
          _gT = 0;
          if (_g == _GAction.jump) _gVy = -_h * 0.55;
          if (_g == _GAction.throwRock) _gFace = 'goliat-cara-grita';
          _gNext =
              (3.2 - 0.4 * _stage - 0.3 * widget.level).clamp(1.2, 4.0) +
              _rnd.nextDouble() * 1.5;
        }
      case _GAction.throwRock:
        if (_gT > 0.55 && _gT - dt <= 0.55) {
          final from = Offset(_gx * _w, _platY - _gH * 0.8);
          final to = Offset(_ovi * _w, _h);
          final dir = (to - from) / (to - from).distance;
          _rocks.add(
            _Bit(
              'goliat-roca',
              from,
              dir * _h * 0.45 * _speedK,
              _w * 0.09,
              spin: 4,
              life: 6,
              gravity: 0,
            ),
          );
        }
        if (_gT > 0.9) _backToWalk();
      case _GAction.shield:
        if (_gT > 1.4) _backToWalk();
      case _GAction.jump:
        _gVy += _h * 1.6 * dt;
        _gy += _gVy * dt;
        _gx = (_gx + _gDir * speed * 1.4 * dt).clamp(0.15, 0.85);
        if (_gy >= 0) {
          _gy = 0;
          _puff(Offset(_gx * _w, _platY), 0.7);
          _backToWalk();
        }
      case _GAction.hurt:
        if (_gT > 0.35) _gFace = 'goliat-cara-dolor';
        if (_gT > 0.8) _backToWalk();
      case _GAction.fall:
        // Mareado: se tambalea en su lugar con estrellitas.
        _gRot = math.sin(_gT * 5) * 0.18;
        _gy = 0;
        if (_gT > 2) {
          _gRot = 0;
          _levelDone();
        }
    }

    final oviRect = Rect.fromLTWH(
      _ovi * _w - _oviH * 0.3,
      _oviTop + _oviH * 0.2,
      _oviH * 0.6,
      _oviH * 0.8,
    );
    for (final rk in _rocks) {
      rk.pos += rk.vel * dt;
      rk.angle += rk.spin * dt;
      if (oviRect.contains(rk.pos)) {
        rk.life = 0;
        _puff(rk.pos, 0.8);
        _loseHeart();
      }
      if (rk.pos.dy > _h + 40) rk.life = 0;
    }
    _rocks.removeWhere((r) => r.life <= 0);
  }

  void _backToWalk() {
    _g = _GAction.walk;
    _gT = 0;
    _gFace = 'goliat-cara-enojado';
  }

  void _tickBits(double dt) {
    final catchRect = Rect.fromCenter(
      center: Offset(_ovi * _w, _oviTop + _oviH * 0.4),
      width: _oviH * 0.8,
      height: _oviH * 0.7,
    );
    for (final b in _bits) {
      b.age += dt;
      b.vel += Offset(0, b.gravity * dt);
      b.pos += b.vel * dt;
      b.angle += b.spin * dt;
      b.size *= 1 + b.grow * dt;
      if (b.prize != null && catchRect.contains(b.pos)) {
        if (b.prize == 'corazon') {
          _hearts = math.min(3, _hearts + 1);
        } else {
          _espigas++;
        }
        b.life = 0;
      }
    }
    _bits.removeWhere((b) => b.age >= b.life || b.pos.dy > _h + 60);
  }

  void _levelDone() {
    _wins++;
    if (_stage >= _lastStage) return _end();
    _stage++;
    _buildLevel();
    _banner = _boss
        ? '¡Goliat furioso! Nivel $_stage'
        : '¡Goliat cayó! Nivel $_stage';
    _bannerT = 2;
  }

  void _end() {
    if (_over) return;
    _over = true;
    _ticker.stop();
    final stars = _hearts <= 0 ? math.min(2, _wins) : 3;
    _banner = _hearts <= 0
        ? '¡Casi! Venciste a Goliat $_wins ${_wins == 1 ? 'vez' : 'veces'}'
        : '¡Venciste a Goliat como David!';
    _bannerT = 3;
    setState(() {});
    final reached = _hearts > 0 ? _stage + 1 : _stage;
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (!mounted) return;
      if (widget.onRun != null) {
        widget.onRun!(
          stars,
          level: reached,
          espigas: _espigas,
          talentos: _wins,
        );
      } else {
        widget.onFinish(stars);
      }
    });
  }

  Widget _img(
    String name, {
    double? w,
    double? h,
    BoxFit fit = BoxFit.contain,
  }) => Image.asset(
    '$_dir/$name.png',
    width: w,
    height: h,
    fit: fit,
    gaplessPlayback: true,
  );

  Widget _goliat(RigLibrary lib) {
    final gr = _goliatRect;
    final walking = _g == _GAction.walk || _g == _GAction.jump;
    final swing = walking ? math.sin(_gStep) * 0.35 : 0.0;
    final bob = walking ? math.cos(_gStep * 2).abs() * -18 : 0.0;
    Widget body;
    if (_g == _GAction.throwRock && _gT > 0.2) {
      body = _img('goliat-pose-tira', h: _gH);
    } else if (_g == _GAction.shield) {
      body = _img('goliat-pose-escudo', h: _gH);
    } else {
      body = RigPuppet(
        library: lib,
        rig: 'goliat',
        height: _gH,
        flip: _gDir < 0,
        poses: {
          'pierna-izq': RigPose(rot: swing, dy: bob),
          'pierna-der': RigPose(rot: -swing, dy: bob),
          'falda': RigPose(dy: bob),
          'torso': RigPose(dy: bob),
          'cabeza': RigPose(
            img: _gFace,
            dy: bob,
            rot: _g == _GAction.hurt ? math.sin(_gT * 30) * 0.15 : 0,
          ),
          'brazo-izq': RigPose(rot: -swing * 0.6, dy: bob),
          'brazo-der': RigPose(rot: swing * 0.6, dy: bob),
          'escudo': RigPose(dy: bob, rot: -swing * 0.3),
          'lanza': RigPose(dy: bob, rot: swing * 0.2),
        },
      );
    }
    return Positioned(
      left: gr.center.dx - _gH * 0.55,
      top: gr.top,
      width: _gH * 1.1,
      height: _gH,
      child: Transform.rotate(
        angle: _gRot,
        child: Center(child: body),
      ),
    );
  }

  /// Zona del botón de tirar (abajo a la derecha), con un margen extra.
  bool _inFire(Offset p) {
    final s = _w * 0.22 + 24;
    return p.dx > _size.width - s && p.dy > _size.height - s;
  }

  Widget _oviBack(RigLibrary lib) {
    // Entrada: saluda de frente, gira y saca la honda de entre su lana.
    if (_entry < 1.25) {
      final turn = _entry < 1.0 ? 1.0 : 1 - (_entry - 1.0) / 0.25;
      final c = AppScope.maybeOf(context)?.mascot?.characterId ?? 'ovejita';
      return Positioned(
        left: _ovi * _w - _oviH * 0.5,
        top: _oviTop - _oviH * 0.05,
        width: _oviH,
        height: _oviH,
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(turn.clamp(0.02, 1.0), 1, 1),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              MascotAvatar(characterId: c, mood: MascotMood.happy, size: _oviH),
              // La honda en la mano, quieta, para que se entienda el juego.
              Positioned(
                right: _oviH * 0.1,
                top: _oviH * 0.45,
                height: _oviH * 0.5,
                child: _img('ovi-honda-colgando', h: _oviH * 0.5),
              ),
            ],
          ),
        ),
      );
    }
    final appear = ((_entry - 1.25) / 0.25).clamp(0.02, 1.0);
    final moving = _oviVel.abs() > 0.05;
    final step = moving ? math.sin(_walk) * 0.3 : 0.0;
    return Positioned(
      left: _ovi * _w - _oviH * 0.36,
      top: _oviTop,
      width: _oviH * 0.72,
      height: _oviH,
      child: Opacity(
        opacity: _flash > 0 && (_flash * 10).floor().isEven ? 0.4 : 1,
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(appear, 1, 1),
          child: RigPuppet(
            library: lib,
            rig: 'ovi',
            height: _oviH,
            poses: {
              'pierna-izq': RigPose(rot: step),
              'pierna-der': RigPose(rot: -step),
              'cola': RigPose(rot: math.sin(_clock * 6) * 0.2),
              // De espalda no se ve la honda ni las manos: solo mira arriba.
              'honda': const RigPose(hide: true),
              'brazo-izq': const RigPose(hide: true),
              'brazo-der': const RigPose(hide: true),
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lib = _lib;
    if (lib == null) return const Center(child: CircularProgressIndicator());
    if (_intro) return _introView();
    return Column(
      children: [
        GamePrompt(
          _bricks.isNotEmpty
              ? 'Toca para moverte · botón para tirar'
              : '¡Alinéate con Goliat y tira!',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                Icon(
                  i < _hearts
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: const Color(0xFFE53935),
                ),
              const SizedBox(width: 6),
              _img('premio-espiga', w: 22, h: 22),
              Text(
                ' $_espigas',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final newSize = Size(box.maxWidth, box.maxHeight);
              if (_size != newSize) {
                final first = _size == Size.zero;
                _size = newSize;
                if (first) _buildLevel();
              }
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                // Tocar o arrastrar mueve a la ovejita hasta ese lugar.
                // El botón de tirar no mueve a la ovejita.
                onTapDown: (d) {
                  if (!_inFire(d.localPosition)) _drag(d.localPosition.dx);
                },
                onPanDown: (d) {
                  if (!_inFire(d.localPosition)) _drag(d.localPosition.dx);
                },
                onPanUpdate: (d) {
                  if (!_inFire(d.localPosition)) _drag(d.localPosition.dx);
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Image.asset(
                          '$_dir/fondo-valle-ela.jpg',
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        left: _w * 0.06,
                        right: _w * 0.06,
                        top: _platY - 4,
                        height: _h * 0.035,
                        child: _img('plataforma', fit: BoxFit.fill),
                      ),
                      for (final b in _bricks)
                        Positioned.fromRect(
                          rect: b.rect,
                          child: _img(b.image, fit: BoxFit.fill),
                        ),
                      _goliat(lib),
                      for (final b in [..._bits, ..._rocks])
                        Positioned(
                          left: b.pos.dx - b.size / 2,
                          top: b.pos.dy - b.size / 2,
                          width: b.size,
                          height: b.size,
                          child: Opacity(
                            opacity: b.prize != null
                                ? 1
                                : (1 - b.age / b.life).clamp(0.0, 1.0),
                            child: Transform.rotate(
                              angle: b.angle,
                              child: _img(b.img),
                            ),
                          ),
                        ),
                      _oviBack(lib),
                      for (final st in _stones)
                        Positioned(
                          left: st.dx - _w * 0.03 * _stoneK,
                          top: st.dy - _w * 0.03 * _stoneK,
                          width: _w * 0.06 * _stoneK,
                          height: _w * 0.06 * _stoneK,
                          child: Transform.rotate(
                            angle: -math.pi / 2,
                            child: _img('ovi-piedra-movimiento'),
                          ),
                        ),
                      Positioned(
                        right: 12,
                        bottom: 12,
                        child: Listener(
                          onPointerDown: (_) => _shoot(),
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 120),
                            opacity: _stones.isEmpty ? 1 : 0.45,
                            child: Container(
                              width: _w * 0.22,
                              height: _w * 0.22,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFFF9A825),
                                border: Border.all(
                                  color: const Color(0xFF5D4037),
                                  width: 4,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x55000000),
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              padding: EdgeInsets.all(_w * 0.045),
                              child: _img('ovi-piedra'),
                            ),
                          ),
                        ),
                      ),
                      if (_bannerT > 0 && _banner != null)
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xEEFFFBF0),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: const Color(0xFF5D4037),
                                width: 3,
                              ),
                            ),
                            child: Text(
                              _banner!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF3E2723),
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

  Widget _introView() {
    final c = AppScope.of(context).mascot?.characterId ?? 'ovejita';
    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset('$_dir/fondo-valle-ela.jpg', fit: BoxFit.cover),
        ),
        SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xF2FFFBF0),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFF5D4037), width: 3),
                ),
                child: const Column(
                  children: [
                    Text(
                      'David y Goliat',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF3E2723),
                      ),
                    ),
                    Text(
                      '1 Samuel 17',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF8D6E63),
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Goliat, un gigante filisteo, se burlaba del pueblo de '
                      'Dios y nadie se animaba a enfrentarlo. David, un '
                      'pastorcito, confió en Dios: con su honda y una piedra '
                      'lo venció.\n¡Ahora te toca a ti!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.35,
                        color: Color(0xFF3E2723),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  MascotAvatar(
                    characterId: c,
                    mood: MascotMood.greeting,
                    size: 140,
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(seconds: 2),
                    builder: (context, t, child) => Transform.rotate(
                      angle: math.sin(t * math.pi * 6) * 0.6,
                      alignment: Alignment.topCenter,
                      child: child,
                    ),
                    child: _img('ovi-honda-colgando', h: 100),
                  ),
                  const SizedBox(width: 8),
                  _img('goliat-ref', h: 150),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xE6FFFFFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Column(
                  children: [
                    _Tip(
                      Icons.swipe_rounded,
                      'Toca o arrastra donde quieras ir y tu ovejita va hasta ahí.',
                    ),
                    _Tip(
                      Icons.touch_app_rounded,
                      'Alinéate y toca el botón de la piedra para tirar (una a la vez).',
                    ),
                    _Tip(
                      Icons.shield_rounded,
                      'Rompe toda la muralla y después apúntale a Goliat.',
                    ),
                    _Tip(
                      Icons.warning_amber_rounded,
                      'Esquiva las rocas que tira Goliat.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _start,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('¡A jugar!'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF43A047),
                  foregroundColor: Colors.white,
                  textStyle: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 30,
                    vertical: 14,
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

class _Tip extends StatelessWidget {
  const _Tip(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Icon(icon, color: const Color(0xFF5D4037)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF3E2723),
            ),
          ),
        ),
      ],
    ),
  );
}
