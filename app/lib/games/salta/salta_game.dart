import 'dart:async';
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
import '../../core/resources/recursos.dart';
import '../../core/sound/vibrar.dart';
import '../../core/interfaz/interfaz.dart';

/// ¡Salta! Moisés sube al monte Sinaí (Éxodo 19:20). La ovejita rebota sola
/// en las nubes y piedras; con el dedo la mueves a los costados. Las nubes
/// grises se deshacen y los resortes te lanzan muy alto. Llega a la cima.
class SaltaGame extends StatefulWidget {
  const SaltaGame({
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
  State<SaltaGame> createState() => _SaltaGameState();
}

class _Rock {
  _Rock(this.x, this.y);
  double x, y;
  double spin = 0;
}

class _P {
  _P(this.x, this.y, this.kind, {this.move = 0});
  double x;
  final double y;
  final double move; // velocidad lateral (nubes que se mueven)
  double dir = 1; // x: 0..1 del ancho; y: alturas de pantalla (arriba = más)
  final String kind; // nube, piedra, gris, resorte
  bool broken = false;
  double breakT = 0;
}

class _Item {
  _Item(this.kind, this.x, this.y);
  final String kind;
  final double x, y;
  bool got = false;
}

class _SaltaGameState extends State<SaltaGame>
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

  double _x = 0.5, _targetX = 0.5, _y = 0.05, _vy = 0, _face = 1;
  double _cam = 0, _hurt = 0;
  final List<_P> _plats = [];
  final List<_Item> _items = [];
  final List<_Rock> _rocks = [];
  double _rockIn = 3;
  late double _goal;

  double get _diff => difficulty(widget.ageLevel, widget.startLevel);

  @override
  void initState() {
    super.initState();
    _goal = 5.0 + widget.startLevel * 1.0;
    var y = 0.0;
    _plats.add(_P(0.5, 0, 'piedra'));
    final gapMax = (0.16 + widget.startLevel * 0.008).clamp(0.16, 0.26);
    while (y < _goal) {
      y += 0.1 + _rnd.nextDouble() * gapMax;
      final r = _rnd.nextDouble();
      final grayChance = (0.06 + widget.startLevel * 0.02).clamp(0.06, 0.3);
      final kind = r < grayChance
          ? 'gris'
          : (r < grayChance + 0.06 ? 'resorte' : (r < 0.6 ? 'nube' : 'piedra'));
      final x = 0.12 + _rnd.nextDouble() * 0.76;
      final moving =
          widget.startLevel >= 3 && kind == 'nube' && _rnd.nextDouble() < 0.35;
      _plats.add(
        _P(x, y, kind, move: moving ? 0.12 + _rnd.nextDouble() * 0.1 : 0),
      );
      if (kind != 'gris' && _rnd.nextDouble() < 0.35) {
        _items.add(
          _Item(_rnd.nextDouble() < 0.12 ? 'talento' : 'datiles', x, y + 0.09),
        );
      }
    }
    if (!widget.showIntro) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _start() {
    setState(() {
      _intro = false;
      _banner = Interfaz.f(
        'salta.salta_game.sube_a_la_cima_nivel',
        '¡Sube a la cima! Nivel {1}',
        [widget.startLevel],
      );
      _bannerT = 1.5;
    });
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = math.min(0.033, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_over || _size == Size.zero || dt <= 0) return;
    _clock += dt;
    _bannerT = math.max(0, _bannerT - dt);
    _hurt = math.max(0, _hurt - dt);

    // Flechas mantenidas: se mueve parejo y se frena al soltar.
    if (_holdDir != 0) {
      _targetX = (_x + _holdDir * 0.1).clamp(0.06, 0.94);
    }
    final dx = (_targetX - _x) * math.min(1, dt * 8);
    if (dx.abs() > 0.0005) _face = dx > 0 ? 1 : -1;
    _x += dx;

    final prev = _y;
    _vy -= 2.6 * _diff * dt;
    _y += _vy * dt;
    if (_vy < 0) {
      for (final p in _plats) {
        if (p.broken) continue;
        final w = p.kind == 'piedra' ? 0.13 : 0.16;
        if ((p.x - _x).abs() < w && prev >= p.y && _y <= p.y) {
          _y = p.y;
          _vy = (p.kind == 'resorte' ? 2.2 : 1.3) * math.sqrt(_diff);
          unawaited(Sonidos.instance.tocar('salto'));
          if (p.kind == 'gris') p.broken = true;
          break;
        }
      }
    }
    for (final p in _plats) {
      if (p.broken) p.breakT += dt;
      if (p.move > 0) {
        p.x += p.dir * p.move * dt;
        if (p.x < 0.15 || p.x > 0.85) p.dir = -p.dir;
      }
    }
    // Piedras que caen del monte (desde el nivel 2).
    if (widget.startLevel >= 2) {
      _rockIn -= dt;
      if (_rockIn <= 0) {
        _rocks.add(_Rock(0.1 + _rnd.nextDouble() * 0.8, _cam + 1.15));
        _rockIn = (4.5 / _diff).clamp(1.6, 5);
      }
    }
    for (final r in _rocks) {
      r.y -= 0.55 * dt;
      r.spin += dt * 4;
      if (_hurt <= 0 &&
          (r.x - _x).abs() < 0.07 &&
          (r.y - _y - 0.06).abs() < 0.07) {
        r.y = -99;
        Vibrar.golpe();
        _hearts--;
        _hurt = 1.2;
        if (_hearts <= 0) return _end(false);
      }
    }
    _rocks.removeWhere((r) => r.y < _cam - 0.3);
    for (final it in _items) {
      if (!it.got &&
          (it.x - _x).abs() < 0.08 &&
          (it.y - _y - 0.05).abs() < 0.07) {
        it.got = true;
        if (it.kind == 'datiles') {
          _espigas++;
          Marcador.instancia.sumar('espiga');
          unawaited(Sonidos.instance.tocar('espiga'));
        } else {
          _talentos++;
          Marcador.instancia.sumar('talento');
          unawaited(Sonidos.instance.tocar('moneda'));
        }
      }
    }

    // La cámara solo sube.
    _cam = math.max(_cam, _y - 0.4);
    if (_y < _cam - 0.1) {
      Vibrar.golpe();
      _hearts--;
      _hurt = 1.2;
      if (_hearts <= 0) return _end(false);
      // Vuelve a la plataforma más cercana bajo la cámara.
      final p = _plats
          .where((p) => !p.broken && p.y >= _cam)
          .fold<_P?>(null, (a, b) => a == null || b.y < a.y ? b : a);
      if (p != null) {
        _x = p.x;
        _targetX = p.x;
        _y = p.y + 0.05;
        _vy = 1.3;
      }
    }
    if (_y >= _goal) return _end(true);
    setState(() {});
  }

  void _end(bool won) {
    if (_over) return;
    _over = true;
    if (won) Marcador.instancia.sumar('meta');
    _ticker.stop();
    _banner = won
        ? Interfaz.t(
            'salta.salta_game.llegaste_a_la_cima_del_monte',
            '¡Llegaste a la cima del monte!',
          )
        : Interfaz.t('salta.salta_game.casi_llegas', '¡Casi llegas!');
    _bannerT = 3;
    setState(() {});
    final stars = won ? (_hearts == 3 ? 3 : 2) : (_y > _goal / 2 ? 1 : 0);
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
        title: Interfaz.t('salta.salta_game.subir_al_monte', 'Subir al monte'),
        reference: Interfaz.t('salta.salta_game.exodo_19_20', 'Éxodo 19:20'),
        story: Interfaz.t(
          'salta.salta_game.dios_llamo_a_moises_a_la',
          'Dios llamó a Moisés a la cima del monte Sinaí, y Moisés subió para escucharlo. ¡Ayuda a tu ovejita a subir de nube en nube hasta lo más alto del monte!',
        ),
        background: '$mundo/fondo-monte.jpg',
        level: widget.startLevel,
        art: MascotAvatar(
          characterId: c,
          mood: MascotMood.celebrating,
          size: 140,
        ),
        tips: [
          (
            Icons.swipe_rounded,
            Interfaz.t(
              'salta.salta_game.manten_apretadas_las_flechas_de_abajo',
              'Mantén apretadas las flechas de abajo para moverte.',
            ),
          ),
          (
            Icons.cloud_rounded,
            Interfaz.t(
              'salta.salta_game.rebota_sola_en_las_nubes_y',
              'Rebota sola en las nubes y las piedras.',
            ),
          ),
          (
            Icons.cloud_off_rounded,
            Interfaz.t(
              'salta.salta_game.las_nubes_grises_se_deshacen_al',
              'Las nubes grises se deshacen al pisarlas.',
            ),
          ),
          (
            Icons.keyboard_double_arrow_up_rounded,
            Interfaz.t(
              'salta.salta_game.los_resortes_te_lanzan_muy_alto',
              'Los resortes te lanzan muy alto.',
            ),
          ),
        ],
        onStart: _start,
      );
    }
    final game = LayoutBuilder(
      builder: (context, box) {
        _size = Size(box.maxWidth, box.maxHeight);
        final w = _size.width, h = _size.height;
        double sy(double y) => h - (y - _cam) * h - h * 0.08;
        final bgH = w * 2576 / 639;
        final prog = (_cam / _goal).clamp(0.0, 1.0);
        final bgTop = -(bgH - h) * (1 - prog);
        return ClipRect(
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: bgTop,
                width: w,
                height: bgH,
                child: Image(
                  image: Recursos.instance.imagen('$mundo/fondo-monte.jpg'),
                  fit: BoxFit.fill,
                ),
              ),
              for (final p in _plats)
                if (sy(p.y) > -60 && sy(p.y) < h + 60)
                  Positioned(
                    left: (p.x - (p.kind == 'piedra' ? 0.12 : 0.16)) * w,
                    top:
                        sy(p.y) -
                        (p.kind == 'resorte' ? w * 0.12 : 6) +
                        p.breakT * 200,
                    width: (p.kind == 'piedra' ? 0.24 : 0.32) * w,
                    height: p.kind == 'resorte'
                        ? w * 0.2
                        : w * (p.kind == 'piedra' ? 0.1 : 0.11),
                    child: Opacity(
                      opacity: (1 - p.breakT * 2).clamp(0.0, 1.0),
                      child: p.kind == 'resorte'
                          ? Column(
                              children: [
                                Expanded(child: spr('resorte')),
                                Expanded(child: spr('nube', fit: BoxFit.fill)),
                              ],
                            )
                          : spr(switch (p.kind) {
                              'gris' => 'nube-gris',
                              'piedra' => 'plat-piedra',
                              _ => 'nube',
                            }, fit: BoxFit.fill),
                    ),
                  ),
              for (final it in _items)
                if (!it.got && sy(it.y) > -40 && sy(it.y) < h + 40)
                  Positioned(
                    left: it.x * w - w * 0.05,
                    top:
                        sy(it.y) -
                        w * 0.1 +
                        math.sin(_clock * 5 + it.x * 9) * 4,
                    width: w * 0.1,
                    height: w * 0.1,
                    child: spr(it.kind),
                  ),
              for (final r in _rocks)
                Positioned(
                  left: r.x * w - w * 0.06,
                  top: sy(r.y) - w * 0.12,
                  width: w * 0.12,
                  height: w * 0.12,
                  child: Transform.rotate(angle: r.spin, child: spr('roca2')),
                ),
              // Altar de la cima (meta).
              if (sy(_goal) > -100)
                Positioned(
                  left: w * 0.25,
                  top: sy(_goal) - w * 0.1,
                  width: w * 0.5,
                  height: w * 0.12,
                  child: spr('plat-piedra', fit: BoxFit.fill),
                ),
              Positioned(
                left: _x * w - w * 0.1,
                top: sy(_y) - w * 0.2,
                width: w * 0.2,
                height: w * 0.2,
                child: Opacity(
                  opacity: _hurt > 0 && (_hurt * 10).floor().isEven ? 0.35 : 1,
                  child: SideSheep(
                    characterId: c,
                    t: _clock,
                    pose: SidePose.jump,
                    faceRight: _face >= 0,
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
                right: 10,
                top: 56,
                bottom: 20,
                width: 10,
                child: RotatedBox(
                  quarterTurns: 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (_y / _goal).clamp(0.0, 1.0),
                      backgroundColor: const Color(0x88FFFFFF),
                      color: const Color(0xFF43A047),
                    ),
                  ),
                ),
              ),
              if (_bannerT > 0 && _banner != null) GameBanner(_banner!),
            ],
          ),
        );
      },
    );
    return Column(
      children: [
        Expanded(child: game),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Row(
            children: [
              HoldButton(
                icon: Icons.arrow_back_rounded,
                size: 80,
                onDown: () => _hold(-1),
                onUp: () {
                  if (_holdDir == -1) _hold(0);
                },
              ),
              const Spacer(),
              HoldButton(
                icon: Icons.arrow_forward_rounded,
                size: 80,
                onDown: () => _hold(1),
                onUp: () {
                  if (_holdDir == 1) _hold(0);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  int _holdDir = 0;

  void _hold(int d) {
    _holdDir = d;
    if (d == 0) _targetX = _x;
  }
}
