import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_scope.dart';
import '../../../core/mascot/mascot_mood.dart';
import '../../mascot/mascot_avatar.dart';
import 'game_kit.dart';
import 'side_sheep.dart';
import '../../../core/resources/recursos.dart';
import '../../../core/content/juegos_datos.dart';

/// Junta tu rebaño (Lucas 15:4-6). Tocas el campo y tu ovejita corre hasta
/// ahí. Aparecen ovejas por un ratito: tócalas a tiempo y tu ovejita va a
/// buscarlas; desde ese momento te siguen. Al juntarlas, llévalas al corral.
class RebanoGame extends StatefulWidget {
  const RebanoGame({
    super.key,
    required this.ageLevel,
    required this.startLevel,
    required this.onRun,
    this.showIntro = true,
    this.lampara = false,
  });

  /// El servidor sorteó una lamparita para esta partida: aparece una vez.
  final bool lampara;

  final int ageLevel;
  final int startLevel;
  final RunFinished onRun;
  final bool showIntro;

  @override
  State<RebanoGame> createState() => _RebanoGameState();
}

class _Sheep {
  _Sheep(this.pos, this.color, this.life);
  Offset pos;
  final String color; // '', 'crema', 'gris'
  double life, age = 0;
  bool following = false;
  int slot = 0;
  double face = 1;
}

class _Pop {
  _Pop(this.kind, this.pos, this.life);
  final String kind; // espiga, lampara
  final Offset pos;
  double life, age = 0;
}

class _Wolf {
  _Wolf(this.pos);
  Offset pos;
  bool fleeing = false;
  _Sheep? carrying;
  double face = 1;
}

class _RebanoGameState extends State<RebanoGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _rnd = math.Random();
  Size _size = Size.zero;
  Duration _last = Duration.zero;

  bool _intro = true, _over = false;
  double _clock = 0;
  late double _timeLeft;
  late final int _goal = math.min(12, 3 + widget.startLevel);
  int _espigas = 0, _lamps = 0;
  bool _lamparaSalio = false;
  String? _banner;
  double _bannerT = 0;

  Offset _ovi = const Offset(0.5, 0.7);
  Offset _target = const Offset(0.5, 0.7);
  double _face = 1;
  _Sheep? _chasing;
  final List<Offset> _trail = [];
  final List<_Sheep> _sheep = [];
  final List<_Pop> _pops = [];
  final List<_Wolf> _wolves = [];
  double _spawnIn = 0.8, _wolfIn = 6;
  Offset? _corral;
  bool _toCorral = false, _closed = false, _entering = false;
  double _enterT = 0;

  double get _diff => difficulty(widget.ageLevel, widget.startLevel);
  int get _following => _sheep.where((s) => s.following).length;

  @override
  void initState() {
    super.initState();
    _timeLeft = 50 + _goal * 2.0;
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
      _banner = 'Junta $_goal ovejas';
      _bannerT = 1.6;
    });
    _ticker.start();
  }

  Offset _rel(Offset p) => Offset(p.dx / _size.width, p.dy / _size.height);

  void _tap(Offset local) {
    if (_over || _intro) return;
    final p = _rel(local);
    // ¿Tocó el corral?
    if (_corral != null && (p - _corral!).distance < 0.12) {
      _toCorral = true;
      _target = _corral!;
      return;
    }
    // ¿Tocó un lobo? Se asusta.
    for (final w in _wolves) {
      if ((p - w.pos).distance < 0.08) {
        w.fleeing = true;
        if (w.carrying != null) {
          w.carrying!.following = false;
          w.carrying!.life = 3;
          w.carrying!.age = 0;
          w.carrying = null;
        }
        return;
      }
    }
    // ¿Tocó una oveja libre?
    for (final s in _sheep) {
      if (!s.following && (p - s.pos).distance < 0.08) {
        _chasing = s;
        _target = s.pos;
        return;
      }
    }
    for (final pop in _pops) {
      if ((p - pop.pos).distance < 0.07) {
        _target = pop.pos;
        return;
      }
    }
    _chasing = null;
    _target = Offset(p.dx.clamp(0.06, 0.94), p.dy.clamp(0.38, 0.95));
  }

  void _tick(Duration now) {
    final dt = math.min(0.033, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_over || _size == Size.zero || dt <= 0) return;
    _clock += dt;
    _bannerT = math.max(0, _bannerT - dt);
    _timeLeft -= dt;
    if (_timeLeft <= 0 && !_entering) return _end(false);

    // La ovejita corre hacia el destino.
    final d = _target - _ovi;
    const speed = 0.55;
    if (d.distance > 0.01) {
      final step = d / d.distance * math.min(d.distance, speed * dt);
      _ovi += step;
      if (step.dx.abs() > 0.0005) _face = step.dx > 0 ? 1 : -1;
      _trail.insert(0, _ovi);
      if (_trail.length > 400) _trail.removeLast();
    }

    // Alcanzó a la oveja que buscaba.
    final ch = _chasing;
    if (ch != null && (ch.pos - _ovi).distance < 0.06) {
      ch.following = true;
      ch.slot = _following;
      _chasing = null;
      _banner = '¡$_following de $_goal!';
      _bannerT = 0.7;
      if (_following >= _goal && _corral == null) {
        _corral = Offset(_rnd.nextBool() ? 0.2 : 0.8, 0.5);
        _banner = '¡Llévalas al corral!';
        _bannerT = 1.6;
      }
    }

    // Llegó al corral con todas.
    if (_toCorral &&
        _corral != null &&
        (_ovi - _corral!).distance < 0.06 &&
        !_entering) {
      _entering = true;
      _enterT = 0;
      // Nadie se queda afuera: los lobos huyen y sueltan lo que llevan.
      for (final w in _wolves) {
        w.fleeing = true;
        if (w.carrying != null) {
          w.carrying!.following = true;
          w.carrying = null;
        }
      }
      for (final s in _sheep) {
        if (s.age <= -999) s.following = true;
      }
      _banner = '¡Adentro, ovejitas!';
      _bannerT = 1.2;
    }
    if (_entering) {
      // Todas entran caminando al corral y se cierra la puerta.
      _enterT += dt;
      final c = _corral!;
      var i = 0;
      final inside = _sheep.where((s) => s.following).toList();
      final cols = math.min(4, math.max(1, inside.length));
      final ar = _size.height > 0 ? _size.width / _size.height : 0.6;
      for (final s in inside) {
        // Dentro del corral, sobre el piso, en filas que caben.
        final col = i % cols, row = i ~/ cols;
        final gx = cols == 1 ? 0.0 : -0.09 + col * 0.18 / (cols - 1);
        final goal = c + Offset(gx, (-0.07 + row * 0.035) * ar);
        final m = goal - s.pos;
        if (m.dx.abs() > 0.001) s.face = m.dx > 0 ? 1 : -1;
        s.pos += m * math.min(1, dt * 3);
        i++;
      }
      _ovi += (c + const Offset(0, 0.07) - _ovi) * math.min(1, dt * 3);
      if (_enterT > 1.8 && !_closed) {
        _closed = true;
        _end(true);
      }
      setState(() {});
      return;
    }

    // Ovejas que siguen: van por el rastro de la ovejita.
    for (final s in _sheep) {
      if (s.following) {
        final idx = math.min(_trail.length - 1, 14 + s.slot * 14);
        if (idx >= 0) {
          final goal = _trail[idx];
          final m = goal - s.pos;
          if (m.distance > 0.002) {
            if (m.dx.abs() > 0.001) s.face = m.dx > 0 ? 1 : -1;
            s.pos += m * math.min(1, dt * 8);
          }
        }
      } else {
        s.age += dt;
      }
    }
    _sheep.removeWhere((s) => !s.following && s.age > s.life && s != _chasing);

    // Aparecen ovejas, espigas y (muy rara vez) una lámpara.
    _spawnIn -= dt;
    if (_spawnIn <= 0 && _corral == null) {
      final pos = Offset(
        0.1 + _rnd.nextDouble() * 0.8,
        0.42 + _rnd.nextDouble() * 0.5,
      );
      final r = _rnd.nextDouble();
      if (r < 0.7) {
        final colors = JuegosDatos.lista('rebano.colores_de_oveja');
        _sheep.add(
          _Sheep(
            pos,
            colors.isEmpty ? '' : colors[_rnd.nextInt(colors.length)],
            (3.2 / _diff).clamp(1.4, 4),
          ),
        );
      } else if (widget.lampara && !_lamparaSalio && _rnd.nextDouble() < 0.35) {
        // La lamparita sorteada sale en algún momento de los primeros
        // segundos (entre las cosas que aparecen que no son ovejas).
        _lamparaSalio = true;
        _pops.add(_Pop('lampara', pos, 2.2));
      } else {
        _pops.add(_Pop('espiga', pos, 2.5));
      }
      _spawnIn = (1.4 / _diff).clamp(0.6, 1.6);
    }
    for (final p in _pops) {
      p.age += dt;
      if ((p.pos - _ovi).distance < 0.06) {
        p.age = 99;
        if (p.kind == 'espiga') {
          _espigas++;
        } else {
          _lamps++;
          _banner = '¡Una lámpara!';
          _bannerT = 1;
        }
      }
    }
    _pops.removeWhere((p) => p.age > p.life);

    // Lobos desde el nivel 3.
    if (widget.startLevel >= 3) {
      _wolfIn -= dt;
      if (_wolfIn <= 0 && _wolves.length < 1 + widget.startLevel ~/ 5) {
        _wolves.add(
          _Wolf(
            Offset(
              _rnd.nextBool() ? -0.1 : 1.1,
              0.45 + _rnd.nextDouble() * 0.45,
            ),
          ),
        );
        _wolfIn = (9 / _diff).clamp(4, 10);
      }
    }
    for (final w in _wolves) {
      final followers = _sheep.where((s) => s.following).toList();
      Offset goal;
      if (w.fleeing || w.carrying != null) {
        goal = Offset(w.pos.dx < 0.5 ? -0.3 : 1.3, w.pos.dy);
      } else if (followers.isNotEmpty) {
        goal = followers.last.pos;
      } else {
        goal = _ovi + const Offset(0.3, 0);
      }
      final m = goal - w.pos;
      final sp = (w.fleeing ? 0.6 : 0.16 * _diff) * dt;
      if (m.distance > 0.001) {
        w.pos += m / m.distance * math.min(m.distance, sp);
        w.face = m.dx > 0 ? 1 : -1;
      }
      if (!w.fleeing &&
          w.carrying == null &&
          followers.isNotEmpty &&
          (followers.last.pos - w.pos).distance < 0.05) {
        w.carrying = followers.last;
        followers.last.following = false;
        followers.last.age = -999; // se queda con el lobo
        _banner = '¡El lobo se llevó una oveja! Tócalo.';
        _bannerT = 1.4;
      }
      if (w.carrying != null) {
        w.carrying!.pos = w.pos + Offset(-0.04 * w.face, -0.02);
      }
    }
    _wolves.removeWhere((w) {
      final out = w.pos.dx < -0.25 || w.pos.dx > 1.25;
      if (out && w.carrying != null) _sheep.remove(w.carrying);
      return out;
    });
    setState(() {});
  }

  void _end(bool won) {
    if (_over) return;
    _over = true;
    _ticker.stop();
    final got = _following;
    final stars = won ? 3 : (got >= _goal * 0.6 ? 2 : (got > 0 ? 1 : 0));
    _banner = won ? '¡Todas en el corral!' : '¡Se acabó el tiempo!';
    _bannerT = 3;
    setState(() {});
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) {
        widget.onRun(
          stars,
          level: won ? widget.startLevel + 1 : widget.startLevel,
          espigas: _espigas,
          talentos: won ? 1 : 0,
          lamps: _lamps,
        );
      }
    });
  }

  Widget _at(Offset p, double size, Widget child, {double anchorY = 1}) =>
      Positioned(
        left: p.dx * _size.width - size / 2,
        top: p.dy * _size.height - size * anchorY,
        width: size,
        height: size,
        child: child,
      );

  Widget _flip(double face, Widget child) =>
      face < 0 ? Transform.flip(flipX: true, child: child) : child;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.maybeOf(context)?.mascot?.characterId ?? 'ovejita';
    if (_intro) {
      return GameIntro(
        title: 'La oveja perdida',
        reference: 'Lucas 15:4-6',
        story:
            'Jesús contó que un buen pastor deja todo para buscar a cada oveja '
            'perdida, y cuando la encuentra se alegra mucho. ¡Ayuda a tu '
            'ovejita a juntar todo el rebaño y llevarlo al corral!',
        level: widget.startLevel,
        art: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            MascotAvatar(characterId: c, mood: MascotMood.happy, size: 120),
            spr('oveja-1', h: 80),
            spr('oveja-crema', h: 70),
          ],
        ),
        tips: const [
          (
            Icons.touch_app_rounded,
            'Toca el campo y tu ovejita corre hasta ahí.',
          ),
          (
            Icons.pets_rounded,
            'Toca una oveja antes de que se esconda: te va a seguir.',
          ),
          (Icons.grass_rounded, 'Junta espigas. ¡A veces aparece una lámpara!'),
          (
            Icons.warning_amber_rounded,
            'Si viene un lobo, tócalo para espantarlo.',
          ),
        ],
        onStart: _start,
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        _size = Size(box.maxWidth, box.maxHeight);
        final w = _size.width;
        final moving = (_target - _ovi).distance > 0.01;
        final items = <(double, Widget)>[];
        for (final s in _sheep) {
          final fade = s.following
              ? 1.0
              : (s.age < 0
                    ? 1.0
                    : (1 - (s.age - s.life + 0.6) / 0.6).clamp(0.0, 1.0));
          final pose = 1 + ((_clock * 7 + s.pos.dx * 10).floor() % 3);
          final img = s.color.isEmpty ? 'oveja-$pose' : 'oveja-${s.color}';
          final hop = s.color.isEmpty
              ? 0.0
              : (math.sin(_clock * 14 + s.pos.dx * 9).abs() * 6);
          items.add((
            s.pos.dy,
            _at(
              s.pos - Offset(0, hop / _size.height),
              w * 0.15,
              Opacity(opacity: fade, child: _flip(-s.face, spr(img))),
            ),
          ));
        }
        for (final p in _pops) {
          items.add((
            p.pos.dy,
            _at(
              p.pos + Offset(0, math.sin(_clock * 5) * 0.01),
              w * 0.1,
              p.kind == 'espiga'
                  ? spr('premio-espiga', dir: 'assets/juegos/honda')
                  : Image(
                      image: Recursos.instance.imagen(
                        'assets/juegos/objetos/lampara.png',
                      ),
                    ),
            ),
          ));
        }
        for (final wf in _wolves) {
          items.add((
            wf.pos.dy,
            _at(
              wf.pos,
              w * 0.2,
              _flip(
                -wf.face,
                spr(
                  wf.fleeing || wf.carrying != null
                      ? 'lobo-huye'
                      : 'lobo-camina',
                ),
              ),
            ),
          ));
        }
        items.add((
          _ovi.dy,
          _at(
            _ovi,
            w * 0.2,
            SideSheep(
              characterId: c,
              t: _clock,
              pose: moving ? SidePose.run : SidePose.idle,
              faceRight: _face >= 0,
            ),
          ),
        ));
        items.sort((a, b) => a.$1.compareTo(b.$1));
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _tap(d.localPosition),
          child: ClipRect(
            child: Stack(
              children: [
                Positioned.fill(child: FieldSky(t: _clock)),
                Positioned(
                  left: 0,
                  right: 0,
                  top: _size.height * 0.33,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF9CD86B), Color(0xFF6FBF4A)],
                      ),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.elliptical(w, 60),
                      ),
                      border: const Border(
                        top: BorderSide(color: Color(0xFF4E8A33), width: 3),
                      ),
                    ),
                  ),
                ),
                if (_corral != null)
                  _at(
                    _corral!,
                    w * 0.36,
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.4, end: 1),
                      duration: const Duration(milliseconds: 500),
                      curve: Curves.easeOutBack,
                      builder: (context, s, ch) =>
                          Transform.scale(scale: s, child: ch),
                      child: spr(_closed ? 'corral-cerrado' : 'corral-abierto'),
                    ),
                    anchorY: 0.6,
                  ),
                for (final it in items) it.$2,
                Positioned(
                  left: 8,
                  right: 8,
                  top: 8,
                  child: Row(
                    children: [
                      HudChip(
                        icon: spr('oveja-1'),
                        text: '$_following/$_goal',
                        width: 88,
                      ),
                      const SizedBox(width: 6),
                      HudChip(
                        icon: spr('premio-espiga', dir: 'assets/juegos/honda'),
                        text: '$_espigas',
                      ),
                      const Spacer(),
                      HudChip(
                        icon: const Icon(Icons.timer_rounded, size: 20),
                        text: '${_timeLeft.ceil()}',
                        width: 70,
                      ),
                    ],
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
