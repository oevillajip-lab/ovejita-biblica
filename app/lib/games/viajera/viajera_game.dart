import 'dart:async';

import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../features/mascot/mascot_avatar.dart';
import '../comun/game_kit.dart';
import '../comun/side_sheep.dart';
import '../../core/resources/recursos.dart';
import '../../core/content/juegos_datos.dart';
import '../../core/sound/sonidos.dart';
import '../../core/sound/vibrar.dart';

/// La ovejita viajera: plataformas de costado al estilo clásico. Se mueve
/// con ← →, salta (doble salto) y rompe cántaros, canastas y cajas
/// saltando encima; a los zorros también se los marea saltándoles encima. Cada nivel combina un paisaje (selva,
/// desierto, aldea, río), un piso y un cielo (día, nublado, noche).
/// El juego va en un recuadro horizontal centrado; arriba el marcador y
/// abajo los controles, así nada se estira en pantallas altas.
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

const _viaje = 'assets/juegos/viaje';

/// Todo se mide en "alturas del recuadro" (u).
class _Plat {
  _Plat(this.x, this.y, this.w, this.img);
  final double x, y, w;
  final String img; // '' = piso del escenario
}

class _Thing {
  _Thing(this.kind, this.x, this.y);
  final String
  kind; // tuna, espinas, zorro, caja, tinaja, canasta, datiles, talento
  double x, y;
  bool gone = false;
  double dead = -1;
  bool get breakable => kind == 'caja' || kind == 'tinaja' || kind == 'canasta';
  bool get pickup => kind == 'datiles' || kind == 'talento';

  /// Lastima a la ovejita (se avisa con «¡!» antes de llegar).
  bool get peligro =>
      !gone &&
      (kind == 'tuna' || kind == 'espinas' || (kind == 'zorro' && dead < 0));
}

const _ground = 0.8;

/// Color desde '#RRGGBB' (archivo de juegos).
Color _hex(String? v, Color normal) {
  if (v == null || v.length != 7 || !v.startsWith('#')) return normal;
  final n = int.tryParse(v.substring(1), radix: 16);
  return n == null ? normal : Color(0xFF000000 | n);
}

class _ViajeraGameState extends State<ViajeraGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _rnd = math.Random();
  Size _box = Size.zero;
  Duration _last = Duration.zero;

  bool _intro = true, _over = false;
  double _clock = 0;
  int _hearts = 3, _espigas = 0, _talentos = 0;
  String? _banner;
  double _bannerT = 0;

  double _px = 0.4, _py = _ground, _vy = 0, _face = 1;
  int _move = 0;
  bool _onGround = true;
  int _jumps = 0;
  double _hurt = 0;

  /// La pista «¡Salta encima!» va solo en la primera caja de la partida.
  _Thing? _primeraCaja;
  bool _pistaLista = false;
  double _safeX = 0.4;

  final List<_Plat> _plats = [];
  final List<_Thing> _things = [];
  late double _goalX;

  late final String _fondo, _base, _cielo;

  /// Proporción ancho/alto de cada imagen del escenario: se lee de la imagen
  /// misma, así un dibujo nuevo con otra forma encaja solo.
  final Map<String, double> _aspect = {};
  bool get _ready => _aspect.length == 3;

  // Datos del escenario (contenido/recursos/assets/juegos/juegos.json).
  Map<String, dynamic> get _piso => Map<String, dynamic>.from(
    JuegosDatos.mapa('viajera.pisos')[_base] as Map? ?? const {},
  );
  double get _baseTop => (_piso['arriba'] as num?)?.toDouble() ?? 0;
  Color get _soil => _hex(_piso['suelo'] as String?, const Color(0xFF4B3527));
  Color get _skyTop => _hex(
    JuegosDatos.mapa('viajera.cielos')[_cielo] as String?,
    const Color(0xFF52B2E4),
  );

  double get _diff => difficulty(widget.ageLevel, widget.startLevel);
  double get _speed => 0.62 + 0.12 * _diff;

  @override
  void initState() {
    super.initState();
    final l = widget.startLevel - 1;
    final temas = JuegosDatos.lista('viajera.temas');
    _fondo = temas[l % temas.length];
    _base = switch (_fondo) {
      'desierto' => 'desierto',
      'aldea' => _rnd.nextBool() ? 'aldea' : 'desierto',
      'selva' => _rnd.nextBool() ? 'selva' : 'rio',
      _ => _rnd.nextBool() ? 'rio' : 'selva',
    };
    _cielo = const ['dia', 'nublado', 'noche'][(l + l ~/ 4) % 3];
    _loadSizes();
    _build();
    if (!widget.showIntro) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  Future<void> _loadSizes() async {
    for (final path in [
      '$_viaje/cielo-$_cielo.jpg',
      '$_viaje/fondo-$_fondo.png',
      '$_viaje/base-$_base.png',
    ]) {
      final size = await Recursos.instance.tamano(path);
      _aspect[path] = size.width / size.height;
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _build() {
    final len = 14.0 + widget.startLevel * 2.5;
    _plats.add(_Plat(-3, _ground, 5, ''));
    var x = 2.0;
    final maxGap =
        (0.28 + widget.startLevel * 0.02).clamp(0.28, 0.5) *
        (widget.ageLevel == 0 ? 0.8 : 1);
    final breakables = JuegosDatos.lista('viajera.rompibles');
    while (x < len) {
      final r = _rnd.nextDouble();
      if (r < 0.3) {
        // Pozo, a veces con una plataforma arriba.
        final gap = 0.25 + _rnd.nextDouble() * maxGap;
        if (_rnd.nextBool()) {
          _plats.add(_Plat(x + gap * 0.1, _ground - 0.24, 0.34, 'plat-piedra'));
          _things.add(_Thing('datiles', x + gap * 0.25, _ground - 0.34));
        }
        x += gap;
      }
      final seg = 1.4 + _rnd.nextDouble() * 1.6;
      _plats.add(_Plat(x, _ground, seg, ''));
      final k = _rnd.nextDouble();
      final hx = x + seg * (0.35 + _rnd.nextDouble() * 0.4);
      if (k < 0.25) {
        _things.add(_Thing(_rnd.nextBool() ? 'tuna' : 'espinas', hx, _ground));
      } else if (k < 0.5) {
        // Cántaro o caja: se rompe con piedras (a veces trae premio).
        _things.add(
          _Thing(breakables[_rnd.nextInt(breakables.length)], hx, _ground),
        );
      } else if (k < 0.75 && widget.startLevel >= 2) {
        _things.add(_Thing('zorro', hx, _ground));
      } else {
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
    _plats.add(_Plat(x, _ground, 4, ''));
    _goalX = x + 1;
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
      _vy = -1.65;
      _jumps = 1;
      _onGround = false;
    } else if (_jumps < 2) {
      _vy = -1.4;
      _jumps = 2;
    }
  }

  void _tick(Duration now) {
    final dt = math.min(0.033, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_over || _box == Size.zero || dt <= 0) return;
    _clock += dt;
    _bannerT = math.max(0, _bannerT - dt);
    _hurt = math.max(0, _hurt - dt);

    final prevX = _px;
    if (_move != 0) {
      _face = _move.toDouble();
      _px = math.max(0.1, _px + _move * _speed * dt);
    }
    // Cajas y cántaros cortan el paso si no se saltan.
    for (final t in _things) {
      if (!t.breakable || t.dead >= 0) continue;
      if ((t.x - _px).abs() < 0.11 && _py > t.y - 0.12) _px = prevX;
    }

    final prevY = _py;
    _vy += 4.4 * dt;
    _py += _vy * dt;
    _onGround = false;
    const half = 0.04;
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
    // Saltar encima de una caja, cántaro o canasta la rompe (rebota un
    // poquito y a veces trae premio).
    for (final t in _things.toList()) {
      if (!t.breakable || t.dead >= 0) continue;
      final top = t.y - 0.17;
      if ((t.x - _px).abs() < 0.11 &&
          prevY <= top + 0.001 &&
          _py >= top &&
          _vy >= 0) {
        _py = top;
        _vy = -1.2;
        _jumps = 1;
        t.dead = 0;
        if (t == _primeraCaja) _pistaLista = true;
        unawaited(Sonidos.instance.tocar('romper'));
        if (_rnd.nextDouble() < 0.5) {
          _things.add(
            _Thing(
              _rnd.nextDouble() < 0.12 ? 'talento' : 'datiles',
              t.x,
              t.y - 0.12,
            ),
          );
        }
      }
    }
    if (_py > 1.25) {
      _hit();
      _px = _safeX;
      _py = _ground - 0.3;
      _vy = 0;
    }

    for (final t in _things.toList()) {
      if (t.gone) continue;
      if (t.kind == 'zorro' && t.dead < 0) {
        t.x -= 0.2 * dt * _diff;
      }
      if (t.dead >= 0) {
        t.dead += dt;
        if (t.dead > 0.9) t.gone = true;
        continue;
      }
      final dx = (t.x - _px).abs(), dy = _py - t.y;
      if (t.pickup) {
        if (dx < 0.1 && (dy + 0.1).abs() < 0.14) {
          t.gone = true;
          if (t.kind == 'datiles') {
            _espigas++;
            unawaited(Sonidos.instance.tocar('espiga'));
          } else {
            _talentos++;
            unawaited(Sonidos.instance.tocar('moneda'));
          }
        }
      } else if (t.kind == 'zorro') {
        if (dx < 0.1 && dy > -0.17 && dy < 0.02) {
          if (_vy > 0 && dy < -0.04) {
            t.dead = 0;
            _vy = -1.2;
          } else {
            _hit();
          }
        }
      } else if (!t.breakable) {
        if (dx < 0.075 && dy > (t.kind == 'tuna' ? -0.18 : -0.12)) _hit();
      }
    }
    _things.removeWhere((t) => t.gone);

    if (_px >= _goalX) return _end(true);
    setState(() {});
  }

  void _hit() {
    if (_hurt > 0) return;
    Vibrar.golpe();
    _hearts--;
    _hurt = 1.3;
    if (_hearts <= 0) _end(false);
  }

  void _end(bool won) {
    if (_over) return;
    _over = true;
    _move = 0;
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

  // ---------- Dibujo ----------

  /// Repite una franja a lo ancho, sin estirarla, desplazada según [off].
  List<Widget> _strip(
    String img,
    double tileW,
    double top,
    double height,
    double off,
    double width,
  ) {
    final start = -(off % tileW);
    return [
      for (var x = start; x < width; x += tileW)
        Positioned(
          left: x,
          top: top,
          width: tileW + 1,
          height: height,
          child: Image(
            image: Recursos.instance.imagen(img),
            fit: BoxFit.fill,
            gaplessPlayback: true,
          ),
        ),
    ];
  }

  Widget _world(String c) {
    final h = _box.height, w = _box.width;
    final cam = math.max(-0.2, _px - (w / h) * 0.3);
    double sx(double x) => (x - cam) * h;

    final skyW = h * _aspect['$_viaje/cielo-$_cielo.jpg']!;
    final fh = h * (_fondo == 'selva' ? 0.5 : 0.36);
    final fw = fh * _aspect['$_viaje/fondo-$_fondo.png']!;
    final gh = h * 0.26;
    final gw = gh * _aspect['$_viaje/base-$_base.png']!;
    final gTop = _ground * h - gh * _baseTop;
    final night = _cielo == 'noche';

    final scene = <Widget>[
      ..._strip('$_viaje/cielo-$_cielo.jpg', skyW, 0, h, cam * h * 0.08, w),
      ..._strip(
        '$_viaje/fondo-$_fondo.png',
        fw,
        _ground * h - fh + gh * 0.12,
        fh,
        cam * h * 0.4,
        w,
      ),
      // Piso por tramos: los pozos quedan como huecos.
      for (final p in _plats)
        if (p.img.isEmpty && sx(p.x + p.w) > -10 && sx(p.x) < w + 10)
          Positioned(
            left: sx(p.x),
            top: gTop,
            width: p.w * h,
            height: h - gTop + 2,
            child: ClipRect(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (
                    var tx = (p.x * h / gw).floor() * gw;
                    tx < (p.x + p.w) * h;
                    tx += gw
                  )
                    Positioned(
                      left: tx - p.x * h,
                      top: 0,
                      width: gw + 1,
                      height: gh,
                      child: Image(
                        image: Recursos.instance.imagen(
                          '$_viaje/base-$_base.png',
                        ),
                        fit: BoxFit.fill,
                        gaplessPlayback: true,
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: gh - 2,
                    bottom: 0,
                    child: ColoredBox(color: _soil),
                  ),
                ],
              ),
            ),
          ),
      for (final p in _plats)
        if (p.img.isNotEmpty && sx(p.x + p.w) > -50 && sx(p.x) < w + 50)
          Positioned(
            left: sx(p.x),
            top: p.y * h - 4,
            width: p.w * h,
            height: h * 0.07,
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
        if (sx(t.x) > -60 && sx(t.x) < w + 60) _thing(t, h, sx),
      // «¡!» sobre los peligros que vienen adelante (en el borde si todavía
      // no se ven), para tener tiempo de saltar.
      for (final t in _things)
        if (t.peligro && t.x > _px + 0.06 && t.x - _px < _avisoDistancia)
          _aviso(t, h, w, sx),
      ?_pistaCaja(h, sx),
      // Sombra en el piso: la ovejita se ve apoyada y no flotando.
      ..._shadow(h, sx),
      Positioned(
        left: sx(_px) - h * 0.09,
        top:
            _py * h -
            h * 0.127 -
            (_onGround && _move != 0
                ? (math.sin(_clock * 18)).abs() * h * 0.01
                : 0),
        width: h * 0.18,
        height: h * 0.126,
        child: Opacity(
          opacity: _hurt > 0 && (_hurt * 10).floor().isEven ? 0.35 : 1,
          child: SideSheep(
            characterId: c,
            t: _clock,
            pose: !_onGround
                ? SidePose.jump
                : (_move != 0 ? SidePose.run : SidePose.idle),
            faceRight: _face >= 0,
          ),
        ),
      ),
      if (night)
        const Positioned.fill(
          child: IgnorePointer(child: ColoredBox(color: Color(0x33001A44))),
        ),
      if (_bannerT > 0 && _banner != null) GameBanner(_banner!),
    ];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _jump(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(children: scene),
      ),
    );
  }

  List<Widget> _shadow(double h, double Function(double) sx) {
    var floor = 9.0;
    for (final p in _plats) {
      if (_px > p.x && _px < p.x + p.w && p.y >= _py - 0.001 && p.y < floor) {
        floor = p.y;
      }
    }
    if (floor > 2) return const [];
    final k = (1 - (floor - _py) * 2.2).clamp(0.35, 1.0);
    return [
      Positioned(
        left: sx(_px) - h * 0.075 * k,
        top: floor * h - h * 0.018,
        width: h * 0.15 * k,
        height: h * 0.034,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Color.fromRGBO(40, 25, 10, 0.28 * k),
            borderRadius: const BorderRadius.all(Radius.elliptical(60, 14)),
          ),
        ),
      ),
    ];
  }

  /// Qué tan adelante (en alturas del recuadro) se avisa un peligro.
  double get _avisoDistancia => JuegosDatos.numero('viajera.aviso', 1.6);

  Widget _aviso(_Thing t, double h, double w, double Function(double) sx) {
    final s = h * 0.09;
    final x = sx(t.x).clamp(s * 0.4, w - s * 1.4);
    return Positioned(
      left: x - s * 0.4,
      top: t.y * h - h * 0.24 - s,
      child: Globito('¡!', tamano: s, latido: (math.sin(_clock * 10) + 1) / 2),
    );
  }

  /// «¡Salta encima!», chiquito, sobre la primera caja que viene.
  Widget? _pistaCaja(double h, double Function(double) sx) {
    if (_pistaLista) return null;
    final t = _primeraCaja ??= _things
        .where((c) => c.breakable)
        .fold<_Thing?>(null, (a, c) => a == null || c.x < a.x ? c : a);
    if (t == null || t.dead >= 0 || !_things.contains(t)) return null;
    if (t.x < _px - 0.15) {
      _pistaLista = true;
      return null;
    }
    if (t.x - _px > 1.2) return null;
    return Positioned(
      left: sx(t.x) - h * 0.2,
      width: h * 0.4,
      top: t.y * h - h * 0.3,
      child: IgnorePointer(
        child: Center(child: Globito('¡Salta encima!', tamano: h * 0.04)),
      ),
    );
  }

  Widget _thing(_Thing t, double h, double Function(double) sx) {
    final s =
        h *
        switch (t.kind) {
          'zorro' => 0.2,
          'tuna' => 0.21,
          'espinas' => 0.17,
          'caja' || 'tinaja' || 'canasta' => 0.18,
          _ => 0.13,
        };
    var name = t.kind;
    if (t.kind == 'zorro') {
      name = t.dead >= 0
          ? 'zorro-mareado'
          : 'zorro-${1 + (_clock * 8).floor() % 3}';
    } else if (t.breakable && t.dead >= 0) {
      name = t.kind == 'caja' ? 'caja-rota' : 'astilla-a';
    }
    final bob = t.pickup ? math.sin(_clock * 5 + t.x) * 4 : 0.0;
    return Positioned(
      left: sx(t.x) - s / 2,
      // Se hunde un poquito el margen transparente del dibujo.
      top: t.y * h - s + bob + (t.pickup ? 0 : s * 0.02),
      width: s,
      height: s,
      child: Opacity(
        opacity: t.dead >= 0 ? (1 - t.dead).clamp(0.0, 1.0) : 1,
        // Apoyado en el piso (los dibujos anchos no quedan flotando).
        child: spr(name, alignment: Alignment.bottomCenter),
      ),
    );
  }

  Widget _controls() {
    return Row(
      children: [
        HoldButton(
          icon: Icons.arrow_back_rounded,
          onDown: () => _move = -1,
          onUp: () {
            if (_move == -1) _move = 0;
          },
        ),
        const SizedBox(width: 10),
        HoldButton(
          icon: Icons.arrow_forward_rounded,
          onDown: () => _move = 1,
          onUp: () {
            if (_move == 1) _move = 0;
          },
        ),
        const Spacer(),
        HoldButton(
          icon: Icons.arrow_upward_rounded,
          color: const Color(0xFF43A047),
          big: true,
          onDown: _jump,
        ),
      ],
    );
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
          (Icons.swap_horiz_rounded, 'Muévete con las flechas ← →.'),
          (
            Icons.arrow_upward_rounded,
            'Salta con el botón verde; tócalo otra vez en el aire para un doble salto.',
          ),
          (
            Icons.inventory_2_rounded,
            'Salta encima de cajas, cántaros y canastas para romperlos.',
          ),
          (Icons.flag_rounded, 'Cuidado con los pozos y llega a la bandera.'),
        ],
        onStart: _start,
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final boxH = math.min(w * 0.95, box.maxHeight * 0.64);
        _box = Size(w - 16, boxH);
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_skyTop, _skyTop, _soil],
              stops: const [0, 0.45, 0.55],
            ),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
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
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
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
              const Spacer(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: SizedBox(
                  width: w - 16,
                  height: boxH,
                  // Hasta saber la forma de cada imagen no se dibuja.
                  child: _ready ? _world(c) : const SizedBox.shrink(),
                ),
              ),
              const Spacer(),
              // Ovejitas que miran desde abajo, entre los controles.
              SizedBox(
                height: 54,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final (i, o) in const [
                      'oveja-crema',
                      'oveja-gris',
                    ].indexed)
                      Transform.translate(
                        offset: Offset(
                          0,
                          -math.sin(_clock * 3 + i * 2).abs() * 4,
                        ),
                        child: Transform.flip(
                          flipX: i == 1,
                          child: spr(o, h: 46),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                child: _controls(),
              ),
            ],
          ),
        );
      },
    );
  }
}
