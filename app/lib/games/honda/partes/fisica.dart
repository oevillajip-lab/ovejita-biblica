// Honda: cada cuadro del juego (piedra, ladrillos, pedazos, golpes y temblor).
part of '../honda_game.dart';

extension _HondaFisica on _HondaGameState {
  void _tick(Duration now) {
    final dt = math.min(0.033, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_over || _size == Size.zero || dt <= 0) return;
    _clock += dt;
    _bannerT = math.max(0, _bannerT - dt);
    _flash = math.max(0, _flash - dt * 2);
    _pull = math.max(0, _pull - dt * 5);
    _cool = math.max(0, _cool - dt);
    if (_entry < _HondaGameState._entryLen) {
      _entry += dt;
      _redibujar(() {});
      return;
    }

    if (_desafio) {
      _restante -= dt;
      _aturdida = math.max(0, _aturdida - dt);
      if (_restante <= 0) {
        _restante = 0;
        _end();
        return;
      }
    }

    // La ovejita sigue al dedo con suavidad (aturdida, se queda quieta).
    final prev = _ovi;
    if (_aturdida > 0) {
      _oviTarget = _ovi;
    } else if (_holdDir != 0) {
      _oviTarget = (_ovi + _holdDir * 0.12).clamp(0.08, 0.92);
    }
    _ovi += (_oviTarget - _ovi) * math.min(1, dt * 9);
    _oviVel = (_ovi - prev) / dt;
    if (_oviVel.abs() > 0.05) {
      final tranco = (_walk / (2 * math.pi)).floor();
      _walk += dt * 14;
      if ((_walk / (2 * math.pi)).floor() != tranco) {
        unawaited(Sonidos.instance.tocar('pasos'));
      }
    }

    _temblor = math.max(0, _temblor - dt);
    _tickStone(dt);
    if (!_over) _tickGoliat(dt);
    if (!_over) _tickCaidas(dt);
    _tickBits(dt);
    _redibujar(() {});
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
            _banner = Interfaz.t(
              'honda.fisica.primero_rompe_toda_la_muralla',
              '¡Primero rompe toda la muralla!',
            );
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
      _banner = Interfaz.t(
        'honda.fisica.muralla_rota_ahora_a_goliat',
        '¡Muralla rota! Ahora, ¡a Goliat!',
      );
      _bannerT = 1.4;
    }
  }

  /// Se rompe el bloque (con un disparo o al caer al piso: ahí suena «tuf»).
  void _breakBrick(_Brick b, {bool alPiso = false}) {
    unawaited(Sonidos.instance.tocar(alPiso ? 'tuf' : 'romper'));
    Marcador.instancia.sumar('bloque');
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
    if (b.lampara) {
      _bits.add(
        _Bit(
          _HondaGameState._lamparaImg,
          c,
          const Offset(0, 60),
          b.rect.height * 1.3,
          gravity: 160,
          life: 6,
          prize: 'lampara',
        ),
      );
    } else if (b.heart) {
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
    unawaited(Sonidos.instance.tocar('golpe'));
    Marcador.instancia.sumar('golpe');
    if (_desafio) {
      _puntos += _dato('golpe', 10);
      _pedradas++;
    }
    _gHp -= _damage;
    _puff(p, 0.8);
    if (_gHp <= 0) {
      _gT = 0;
      _gBlink = 0;
      _g = _GAction.fall;
      _gFace = 'goliat-cara-mareado';
      _banner = Interfaz.t(
        'honda.fisica.goliat_quedo_mareado',
        '¡Goliat quedó mareado!',
      );
      _bannerT = 1.6;
      return;
    }
    // No se congela: parpadea, dice «¡OH!» y sigue con lo que hacía.
    unawaited(Sonidos.instance.tocar('oh'));
    _gBlink = _gBlinkLen;
    if (_g != _GAction.throwRock) _gFace = 'goliat-cara-sorpresa';
  }

  void _loseHeart() {
    _flash = 1;
    Vibrar.golpe();
    if (_desafio) {
      // En el desafío no se pierde: menos puntos y un momento aturdida.
      _puntos = math.max(0, _puntos - _dato('te_pega', 5));
      _golpes++;
      _aturdida = 1;
      return;
    }
    _hearts--;
    if (_hearts <= 0) _end();
  }

  /// Bloques sueltos por el pisotón: titilan, caen rápido y se rompen al
  /// tocar el piso (nunca quedan como obstáculo). Si te pegan, es un golpe.
  void _tickCaidas(double dt) {
    final oviRect = _oviRect;
    for (final b in _bricks) {
      if (b.titila > 0) {
        b.titila = math.max(0, b.titila - dt);
        if (b.titila == 0) b.cae = _h * 0.5;
        continue;
      }
      final v = b.cae;
      if (v == null) continue;
      final nueva = v + _h * 3.5 * dt;
      b.cae = nueva;
      b.rect = b.rect.shift(Offset(0, nueva * dt));
      if (b.rect.overlaps(oviRect)) {
        _loseHeart();
        b.hits = 0;
        _breakBrick(b, alPiso: true);
      } else if (b.rect.bottom >= _pisoY) {
        b.hits = 0;
        _breakBrick(b, alPiso: true);
      }
    }
    _bricks.removeWhere((b) => b.hits <= 0);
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
        unawaited(
          Sonidos.instance.tocar(switch (b.prize) {
            'lampara' => 'lampara',
            'espiga' => 'espiga',
            _ => 'premio',
          }),
        );
        if (b.prize == 'corazon') {
          _hearts = math.min(3, _hearts + 1);
        } else if (b.prize == 'lampara') {
          _lamparaAtrapada = true;
          _banner = Interfaz.t('honda.fisica.una_lamparita', '¡Una lamparita!');
          _bannerT = 1.5;
        } else {
          _espigas++;
          Marcador.instancia.sumar('espiga');
        }
        b.life = 0;
      }
    }
    _bits.removeWhere((b) => b.age >= b.life || b.pos.dy > _h + 60);
  }

  /// La pantalla tiembla [seg] segundos con esa [fuerza] (px).
  void _temblar(double seg, double fuerza) {
    if (_temblor <= 0 || fuerza >= _temblorFuerza) {
      _temblorLargo = seg;
      _temblorFuerza = fuerza;
    }
    _temblor = math.max(_temblor, seg);
  }

  /// Corrimiento de la pantalla mientras tiembla.
  Offset get _sacudida {
    if (_temblor <= 0) return Offset.zero;
    final k = _temblorFuerza * (_temblor / _temblorLargo);
    return Offset(
      (_rnd.nextDouble() * 2 - 1) * k,
      (_rnd.nextDouble() * 2 - 1) * k,
    );
  }
}
