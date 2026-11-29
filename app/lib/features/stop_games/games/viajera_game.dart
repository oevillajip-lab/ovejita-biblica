import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_scope.dart';
import '../../../core/mascot/mascot_mood.dart';
import '../../mascot/mascot_avatar.dart';
import 'game_kit.dart';
import 'side_sheep.dart';

/// La ovejita viajera (de costado, tipo Mario). Corre sola hacia la derecha;
/// tocar es saltar (y un segundo toque, doble salto). Hay pozos, tunas,
/// espinas y zorritos (se los aplasta cayendo encima). Al llegar a la
/// bandera junto a la carpa del pastor se pasa de nivel.
class ViajeraGame extends StatefulWidget {
  const ViajeraGame({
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
  State<ViajeraGame> createState() => _ViajeraGameState();
}

/// Todo se mide en "alturas de pantalla" (u).
class _Plat {
  _Plat(this.x, this.y, this.w, this.img);
  final double x, y, w;
  final String img;
}

class _Thing {
  _Thing(this.kind, this.x, this.y);
  final String kind; // tuna, espinas, zorro, datiles, talento
  double x, y;
  bool gone = false;
  double dead = -1;
}

const _ground = 0.84;

class _ViajeraGameState extends State<ViajeraGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _rnd = math.Random();
  Size _size = Size.zero;
  Duration _last = Duration.zero;

  bool _intro = true, _over = false;
  double _clock = 0;
  int _hearts = 3, _espigas = 0, _talentos = 0;
  String? _banner;
  double _bannerT = 0;

  double _px = 0.4, _py = _ground, _vy = 0;
  bool _onGround = true;
  int _jumps = 0;
  double _hurt = 0;
  double _safeX = 0.4;

  final List<_Plat> _plats = [];
  final List<_Thing> _things = [];
  late double _goalX;

  double get _diff => difficulty(widget.ageLevel, widget.startLevel);
  double get _speed => 0.5 * _diff;

  @override
  void initState() {
    super.initState();
    _build();
    if (!widget.showIntro) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _build() {
    final len = 14.0 + widget.startLevel * 2.5;
    var x = 0.0;
    _plats.add(_Plat(-1, _ground, 3, 'plat-pasto'));
    x = 2;
    final maxGap =
        (0.28 + widget.startLevel * 0.02).clamp(0.28, 0.5) *
        (widget.ageLevel == 0 ? 0.8 : 1);
    while (x < len) {
      final r = _rnd.nextDouble();
      if (r < 0.3) {
        // Pozo, a veces con una plataforma arriba.
        final gap = 0.22 + _rnd.nextDouble() * maxGap;
        if (_rnd.nextBool()) {
          _plats.add(_Plat(x + gap * 0.1, _ground - 0.22, 0.32, 'plat-piedra'));
          _things.add(_Thing('datiles', x + gap * 0.25, _ground - 0.32));
        }
        x += gap;
      }
      final seg = 1.2 + _rnd.nextDouble() * 1.6;
      _plats.add(_Plat(x, _ground, seg, 'plat-pasto'));
      // Algo en el suelo del tramo.
      final k = _rnd.nextDouble();
      final hx = x + seg * (0.35 + _rnd.nextDouble() * 0.4);
      if (k < 0.3) {
        _things.add(_Thing(_rnd.nextBool() ? 'tuna' : 'espinas', hx, _ground));
      } else if (k < 0.6 && widget.startLevel >= 2) {
        _things.add(_Thing('zorro', hx, _ground));
      } else if (k < 0.85) {
        // Plataforma alta con premio.
        _plats.add(_Plat(hx - 0.3, _ground - 0.3, 0.6, 'plat-pasto'));
        _things.add(
          _Thing(
            _rnd.nextDouble() < 0.18 ? 'talento' : 'datiles',
            hx,
            _ground - 0.42,
          ),
        );
      }
      for (var i = 0; i < 2; i++) {
        _things.add(_Thing('datiles', x + 0.3 + i * 0.25, _ground - 0.1));
      }
      x += seg;
    }
    _plats.add(_Plat(x, _ground, 2.5, 'plat-pasto'));
    _goalX = x + 0.8;
  }

  void _start() {
    setState(() {
      _intro = false;
      _banner = 'Nivel ${widget.startLevel}';
      _bannerT = 1.3;
    });
    _ticker.start();
  }

  void _jump() {
    if (_over || _intro) return;
    if (_onGround) {
      _vy = -1.6;
      _jumps = 1;
      _onGround = false;
    } else if (_jumps < 2) {
      _vy = -1.35;
      _jumps = 2;
    }
  }

  void _tick(Duration now) {
    final dt = math.min(0.033, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_over || _size == Size.zero || dt <= 0) return;
    _clock += dt;
    _bannerT = math.max(0, _bannerT - dt);
    _hurt = math.max(0, _hurt - dt);

    _px += _speed * dt;
    final prevY = _py;
    _vy += 4.4 * dt;
    _py += _vy * dt;
    _onGround = false;
    const half = 0.05;
    for (final p in _plats) {
      if (_px + half > p.x &&
          _px - half < p.x + p.w &&
          prevY <= p.y + 0.001 &&
          _py >= p.y &&
          _vy >= 0) {
        _py = p.y;
        _vy = 0;
        _onGround = true;
        _jumps = 0;
        if (p.y == _ground) _safeX = _px;
      }
    }
    // Se cayó en un pozo.
    if (_py > 1.2) {
      _hit();
      _px = _safeX;
      _py = _ground - 0.3;
      _vy = 0;
    }

    for (final t in _things) {
      if (t.gone) continue;
      if (t.kind == 'zorro' && t.dead < 0) t.x -= 0.18 * dt * _diff;
      if (t.dead >= 0) {
        t.dead += dt;
        if (t.dead > 1) t.gone = true;
        continue;
      }
      final dx = (t.x - _px).abs(), dy = _py - t.y;
      switch (t.kind) {
        case 'datiles':
        case 'talento':
          if (dx < 0.08 && (dy + 0.08).abs() < 0.12) {
            t.gone = true;
            if (t.kind == 'datiles') {
              _espigas++;
            } else {
              _talentos++;
            }
          }
        case 'zorro':
          if (dx < 0.09 && dy > -0.14 && dy < 0.02) {
            if (_vy > 0 && dy < -0.04) {
              t.dead = 0;
              _vy = -1.2;
            } else {
              _hit();
            }
          }
        default:
          if (dx < 0.07 && dy > (t.kind == 'tuna' ? -0.15 : -0.1)) _hit();
      }
    }
    _things.removeWhere((t) => t.gone);

    if (_px >= _goalX) return _end(true);
    setState(() {});
  }

  void _hit() {
    if (_hurt > 0) return;
    _hearts--;
    _hurt = 1.3;
    if (_hearts <= 0) _end(false);
  }

  void _end(bool won) {
    if (_over) return;
    _over = true;
    _ticker.stop();
    _banner = won
        ? '¡Llegaste a la carpa del pastor!'
        : '¡Casi! Inténtalo otra vez';
    _bannerT = 3;
    setState(() {});
    final stars = won ? (_hearts == 3 ? 3 : 2) : 1;
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) {
        widget.onRun(
          stars,
          level: won ? widget.startLevel + 1 : widget.startLevel,
          espigas: _espigas,
          talentos: _talentos,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.maybeOf(context)?.mascot?.characterId ?? 'ovejita';
    if (_intro) {
      return GameIntro(
        title: 'De viaje con Abraham',
        reference: 'Génesis 12:1-5',
        story:
            'Dios le dijo a Abraham: «Ve a la tierra que yo te mostraré». '
            'Abraham confió y salió de viaje con su familia y sus rebaños. '
            '¡Acompaña a tu ovejita hasta la carpa del pastor!',
        background: '$mundo/fondo-viajera.jpg',
        level: widget.startLevel,
        art: MascotAvatar(characterId: c, mood: MascotMood.greeting, size: 140),
        tips: const [
          (
            Icons.touch_app_rounded,
            'Toca para saltar; toca otra vez en el aire para un doble salto.',
          ),
          (
            Icons.warning_amber_rounded,
            'Cuidado con los pozos, las tunas y las espinas.',
          ),
          (
            Icons.pets_rounded,
            'Cae encima de los zorritos para que no te molesten.',
          ),
          (Icons.flag_rounded, 'Llega a la bandera para pasar de nivel.'),
        ],
        onStart: _start,
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        _size = Size(box.maxWidth, box.maxHeight);
        final h = _size.height;
        final cam = _px - (_size.width / h) * 0.3;
        double sx(double x) => (x - cam) * h;
        final bgW = h * 2121 / 900;
        final bgOff = -((cam * h * 0.4) % bgW);
        final frame = (_clock * 9).floor().isEven;
        final img = !_onGround ? 'saltar' : (frame ? 'correr-1' : 'correr-2');
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _jump(),
          child: ClipRect(
            child: Stack(
              children: [
                for (var i = 0; i < 3; i++)
                  Positioned(
                    left: bgOff + i * bgW,
                    top: 0,
                    width: bgW + 1,
                    height: h,
                    child: Image.asset(
                      '$mundo/fondo-viajera.jpg',
                      fit: BoxFit.fill,
                    ),
                  ),
                for (final p in _plats)
                  if (sx(p.x + p.w) > -50 && sx(p.x) < _size.width + 50)
                    Positioned(
                      left: sx(p.x),
                      top: p.y * h - 4,
                      width: p.w * h,
                      height: p.y == _ground ? h * (1 - _ground) + 8 : h * 0.07,
                      child: spr(p.img, fit: BoxFit.fill),
                    ),
                Positioned(
                  left: sx(_goalX) - h * 0.05,
                  top: _ground * h - h * 0.3,
                  width: h * 0.42,
                  height: h * 0.3,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(child: spr('bandera')),
                      Expanded(flex: 2, child: spr('carpa-llegada')),
                    ],
                  ),
                ),
                for (final t in _things)
                  if (sx(t.x) > -60 && sx(t.x) < _size.width + 60)
                    Builder(
                      builder: (_) {
                        final s =
                            h *
                            (t.kind == 'zorro'
                                ? 0.13
                                : (t.kind == 'tuna' ? 0.14 : 0.08));
                        final name = t.kind == 'zorro'
                            ? (t.dead >= 0
                                  ? 'zorro-mareado'
                                  : 'zorro-${1 + (_clock * 8).floor() % 3}')
                            : t.kind;
                        final bob = (t.kind == 'datiles' || t.kind == 'talento')
                            ? math.sin(_clock * 5 + t.x) * 4
                            : 0.0;
                        return Positioned(
                          left: sx(t.x) - s / 2,
                          top: t.y * h - s + bob,
                          width: s,
                          height: s,
                          child: spr(name),
                        );
                      },
                    ),
                Positioned(
                  left: sx(_px) - h * 0.09,
                  top:
                      _py * h -
                      h * 0.16 -
                      (_onGround
                          ? (math.sin(_clock * 18)).abs() * h * 0.012
                          : 0),
                  width: h * 0.18,
                  height: h * 0.16,
                  child: Opacity(
                    opacity: _hurt > 0 && (_hurt * 10).floor().isEven
                        ? 0.35
                        : 1,
                    child: SideSheep(
                      characterId: c,
                      t: _clock,
                      pose: img == 'saltar' ? SidePose.jump : SidePose.run,
                    ),
                  ),
                ),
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
                  right: 8,
                  top: 50,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (_px / _goalX).clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: const Color(0x88FFFFFF),
                      color: const Color(0xFF43A047),
                    ),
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
