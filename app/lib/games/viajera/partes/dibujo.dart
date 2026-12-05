// Viajera: dibujo del mundo, sombras, avisos y controles.
part of '../viajera_game.dart';

extension _ViajeraDibujo on _ViajeraGameState {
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
        child: Center(
          child: Globito(
            Interfaz.t('viajera.dibujo.salta_encima', '¡Salta encima!'),
            tamano: h * 0.04,
          ),
        ),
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
}
