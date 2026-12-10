// Honda: lo que hace Goliat (caminar, tirar rocas, pisotear) y su dibujo.
part of '../honda_game.dart';

extension _HondaGoliat on _HondaGameState {
  void _tickGoliat(double dt) {
    _gT += dt;
    if (_gBlink > 0) {
      _gBlink = math.max(0, _gBlink - dt);
      if (_gBlink == 0 && _gFace == 'goliat-cara-sorpresa') {
        _gFace = 'goliat-cara-enojado';
      }
    }
    final speed = _gSpeed * _speedK;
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
          final roll = _rndGoliat.nextDouble();
          _g = roll < 0.45
              ? _GAction.throwRock
              : (roll < 0.7 ? _GAction.shield : _GAction.jump);
          _gT = 0;
          if (_g == _GAction.jump) _gVy = -_h * 0.55;
          if (_g == _GAction.shield) _piso = false;
          if (_g == _GAction.throwRock) {
            _gFace = 'goliat-cara-grita';
            unawaited(Sonidos.instance.tocar('grrwaah'));
          }
          _gNext =
              // Cada nivel tira más seguido (hasta la pausa mínima).
              (3.2 - 0.4 * _stage - 0.3 * widget.level).clamp(
                JuegosDatos.numero('honda.goliat.pausa_minima', 0.8),
                4.0,
              ) +
              _rndGoliat.nextDouble() * 1.5;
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
              dir * _h * _rockSpeed * _speedK,
              _w * 0.09,
              spin: 4,
              life: 6,
              gravity: 0,
            ),
          );
        }
        if (_gT > 0.9) _backToWalk();
      case _GAction.shield:
        // El gigante se agranda, da un saltito y pisa fuerte: tiembla todo.
        if (_gT < 0.3) {
          _gy = -_h * 0.05 * math.sin(_gT / 0.3 * math.pi);
        } else {
          _gy = 0;
          if (!_piso) {
            _piso = true;
            _pisotear();
          }
        }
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
      case _GAction.fall:
        // Mareado: se tambalea en su lugar con estrellitas.
        _gRot = math.sin(_gT * 5) * 0.18;
        _gy = 0;
        if (_gT > 2) {
          _gRot = 0;
          _levelDone();
        }
    }

    final oviRect = _oviRect;
    for (final rk in _rocks) {
      rk.pos += rk.vel * dt;
      rk.angle += rk.spin * dt;
      if (oviRect.contains(rk.pos)) {
        rk.life = 0;
        _puff(rk.pos, 0.8);
        _loseHeart();
      } else if (rk.pos.dy + rk.size * 0.3 >= _pisoY) {
        // Toca el piso: se parte en dos.
        rk.life = 0;
        _rocaAlPiso(rk);
      }
    }
    _rocks.removeWhere((r) => r.life <= 0);
    for (final pz in _pedazos) {
      pz.age += dt;
      pz.vel += Offset(0, pz.gravity * dt);
      pz.pos += pz.vel * dt;
      pz.angle += pz.spin * dt;
      if (pz.pos.dy > _pisoY) {
        pz.pos = Offset(pz.pos.dx, _pisoY);
        pz.vel = Offset(pz.vel.dx * 0.5, -pz.vel.dy * 0.25);
      }
      if (pz.hiere && oviRect.inflate(pz.size * 0.3).contains(pz.pos)) {
        // Solo una vez por roca, aunque toquen los dos pedazos.
        for (final otro in _pedazos) {
          if (otro.grupo == pz.grupo) otro.hiere = false;
        }
        _loseHeart();
      }
    }
    _pedazos.removeWhere((p) => p.age >= p.life);
  }

  /// Pisotón: retumba, tiembla todo y se suelta el bloque que está justo
  /// encima de la ovejita (el de más abajo de esa columna).
  void _pisotear() {
    unawaited(Sonidos.instance.tocar('pisoton'));
    Vibrar.fuerte();
    _temblar(0.6, _h * 0.02);
    _puff(Offset(_gx * _w, _platY), 1.3);
    final x = _ovi * _w;
    _Brick? elegido;
    for (final b in _bricks) {
      if (b.suelto || (b.rect.center.dx - x).abs() > b.rect.width * 0.6) {
        continue;
      }
      if (elegido == null || b.rect.top > elegido.rect.top) elegido = b;
    }
    elegido?.titila = 0.35;
  }

  /// La roca de Goliat toca el piso: «tuf», tiembla un poco la pantalla,
  /// el teléfono vibra suave y se parte en dos pedazos que saltan poquito
  /// hacia los costados (si estás muy cerca, te lastiman).
  void _rocaAlPiso(_Bit rk) {
    unawaited(Sonidos.instance.tocar('tuf'));
    Vibrar.suave();
    _temblar(0.25, _h * 0.008);
    final p = Offset(rk.pos.dx, _pisoY - rk.size * 0.2);
    _puff(p, 0.9);
    final g = ++_grupos;
    for (final lado in const [-1.0, 1.0]) {
      _pedazos.add(
        _Bit(
            'goliat-roca',
            p,
            Offset(lado * _w * 0.32, -_h * 0.22),
            rk.size * 0.55,
            spin: lado * 7,
            life: 0.6,
            gravity: _h * 2.4,
          )
          ..hiere = true
          ..grupo = g,
      );
    }
  }

  void _backToWalk() {
    _g = _GAction.walk;
    _gT = 0;
    _gFace = _gBlink > 0 ? 'goliat-cara-sorpresa' : 'goliat-cara-enojado';
  }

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
          'mano-izq': RigPose(dy: bob),
          'mano-der': RigPose(dy: bob),
          'cabeza': RigPose(
            img: _gFace,
            dy: bob,
            rot: _gBlink > 0 ? math.sin(_gBlink * 40) * 0.12 : 0,
          ),
          'brazo-izq': RigPose(rot: -swing * 0.6, dy: bob),
          'brazo-der': RigPose(rot: swing * 0.6, dy: bob),
          'escudo': RigPose(dy: bob, rot: -swing * 0.3),
          'lanza': RigPose(dy: bob, rot: swing * 0.2),
        },
      );
    }
    // Recién golpeado: titila (como la ovejita cuando le pegan).
    final titila = _gBlink > 0 && (_gBlink * 12).floor().isEven;
    return Positioned(
      left: gr.center.dx - _gH * 0.55,
      top: gr.top,
      width: _gH * 1.1,
      height: _gH,
      child: Opacity(
        opacity: titila ? 0.45 : 1,
        child: Transform.rotate(
          angle: _gRot,
          child: Center(child: body),
        ),
      ),
    );
  }
}
