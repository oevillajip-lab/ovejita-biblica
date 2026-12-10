// Viajera: armar el camino, empezar, saltar, cada cuadro y final.
part of '../viajera_game.dart';

extension _ViajeraPartida on _ViajeraGameState {
  Future<void> _loadSizes() async {
    for (final path in [
      '$_viaje/cielo-$_cielo.jpg',
      '$_viaje/fondo-$_fondo.png',
      '$_viaje/base-$_base.png',
    ]) {
      final size = await Recursos.instance.tamano(path);
      _aspect[path] = size.width / size.height;
    }
    if (mounted) _redibujar(() {});
  }

  void _build() {
    final len = 14.0 + _nivel * 2.5;
    _plats.add(_Plat(-3, _ground, 5, ''));
    var x = 2.0;
    final maxGap =
        (0.28 + _nivel * 0.02).clamp(0.28, 0.5) *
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
      } else if (k < 0.75 && _nivel >= 2) {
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
    _redibujar(() {
      _intro = false;
      _banner = Interfaz.f('viajera.partida.nivel', 'Nivel {1}', [_nivel]);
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
        Marcador.instancia.sumar('caja');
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
            Marcador.instancia.sumar('espiga');
            unawaited(Sonidos.instance.tocar('espiga'));
          } else {
            _talentos++;
            Marcador.instancia.sumar('talento');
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

    if (_px >= _goalX) return _llegar();
    _redibujar(() {});
  }

  /// Llegó a la carpa: suma y, si quedan tramos, sigue el próximo nivel
  /// (mismo paisaje, camino nuevo, más largo y más rápido).
  void _llegar() {
    _ganados++;
    Marcador.instancia.sumar('meta');
    if (_ganados >= _tramos) return _end(true);
    unawaited(Sonidos.instance.tocar('nivel'));
    _nivel++;
    _plats.clear();
    _things.clear();
    _px = 0.4;
    _safeX = 0.4;
    _py = _ground;
    _vy = 0;
    _onGround = true;
    _jumps = 0;
    _build();
    _banner = Interfaz.f(
      'viajera.partida.nivel_sigue',
      '¡Nivel {1}! Más rápido',
      [_nivel],
    );
    _bannerT = 1.6;
    _redibujar(() {});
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
        ? Interfaz.t(
            'viajera.partida.llegaste_a_la_carpa_del_pastor',
            '¡Llegaste a la carpa del pastor!',
          )
        : Interfaz.t(
            'viajera.partida.casi_intentalo_otra_vez',
            '¡Casi! Inténtalo otra vez',
          );
    _bannerT = 3;
    _redibujar(() {});
    // Todos los tramos: 3 estrellas sin golpes; si se cortó a mitad, cuenta
    // lo que llegó.
    final stars = won ? (_hearts == 3 ? 3 : 2) : (_ganados > 0 ? 2 : 1);
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) {
        widget.onRun(
          stars,
          level: widget.startLevel + _ganados,
          espigas: _espigas,
          talentos: _talentos,
        );
      }
    });
  }
}
