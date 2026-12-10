// Junta tu rebaño: cada cuadro (Ovi, ovejas, corral y premios) y el control.
part of '../rebano_game.dart';

extension _RebanoMovimiento on _RebanoGameState {
  /// Distancia en anchos de pantalla (corrige lo alargado del teléfono).
  double _dist(Offset a, Offset b) {
    if (_size == Size.zero) return 1;
    final d = a - b;
    return math.sqrt(
      d.dx * d.dx + math.pow(d.dy * _size.height / _size.width, 2).toDouble(),
    );
  }

  /// Avanza [p] hacia [dir] (vector en anchos de pantalla) [paso] anchos.
  Offset _avanzar(Offset p, Offset dir, double paso) {
    final largo = dir.distance;
    if (largo < 1e-6) return p;
    final u = dir / largo;
    return p + Offset(u.dx * paso, u.dy * paso * _size.width / _size.height);
  }

  /// Vector de [a] a [b] en anchos de pantalla.
  Offset _hacia(Offset a, Offset b) {
    final d = b - a;
    return Offset(d.dx, d.dy * _size.height / _size.width);
  }

  void _dedoAbajo(PointerDownEvent e) {
    if (_over || _intro) return;
    final p = e.localPosition;
    if ((p - _centroBoton).distance < _radioBoton * 1.6 && _dedoBoton == null) {
      _dedoBoton = e.pointer;
      _apretando = true;
      return;
    }
    if (p.dx < _size.width * 0.55 && p.dy > _size.height * 0.45) {
      _dedoJoy ??= e.pointer;
      if (_dedoJoy == e.pointer) _moverJoy(p);
    }
  }

  void _dedoArriba(int pointer) {
    if (pointer == _dedoJoy) {
      _dedoJoy = null;
      _joy = Offset.zero;
    }
    if (pointer == _dedoBoton) {
      _dedoBoton = null;
      _apretando = false;
    }
  }

  void _tick(Duration now) {
    final dt = math.min(0.033, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_over || _size == Size.zero || dt <= 0) return;
    _clock += dt;
    _bannerT = math.max(0, _bannerT - dt);

    if (!_adentro) {
      _timeLeft -= dt;
      if (_timeLeft <= 0) {
        _timeLeft = 0;
        _end(false);
        return;
      }
    }

    _moverOvi(dt);
    _entrarOvejas(dt);
    _moverOvejas(dt);
    _juntar(dt);
    if (!_desafio) _premiosTick(dt);
    if (_corral) _corralTick(dt);
    _redibujar(() {});
  }

  void _moverOvi(double dt) {
    if (_corral && (_adentro || _pasoOvi > 0)) {
      // Entra sola al corral y ahí se queda quieta.
      final meta = _pasoOvi == 0 ? _puerta : _lugarOvi;
      if (_pasoOvi < 2) {
        final dir = _hacia(_ovi, meta);
        final paso = _velocidad * dt;
        if (dir.distance <= paso) {
          _ovi = meta;
          _pasoOvi++;
          if (_pasoOvi == 2) _quietaT = _clock;
        } else {
          _ovi = _avanzar(_ovi, dir, paso);
          if (dir.dx.abs() > 0.001) _cara = dir.dx > 0 ? 1 : -1;
        }
        _moviendo = _pasoOvi < 2;
        _anotarRastro();
      } else {
        _moviendo = false;
      }
      return;
    }
    _moviendo = _joy.distance > 0.15;
    if (_moviendo) {
      final antes = _ovi;
      _ovi = _enPasto(_avanzar(_ovi, _joy, _velocidad * _joy.distance * dt));
      if (_joy.dx.abs() > 0.1) _cara = _joy.dx > 0 ? 1 : -1;
      if ((_ovi - antes).distance > 0) _anotarRastro();
    }
    // Con el corral abierto, al acercarse a la puerta (o meterse) entra.
    if (_corral && _pasoOvi == 0) {
      final cerca = _dist(_ovi, _puerta) < 0.1;
      final adentro =
          (_ovi.dx - _lugarOvi.dx).abs() < _corralAncho * 0.2 &&
          _ovi.dy < _corralAbajo &&
          _ovi.dy > _enCorral(0, 0.4).dy;
      if (cerca || adentro) {
        _adentro = true;
        _pasoOvi = adentro ? 1 : 0;
        _apretando = false;
        _banner = Interfaz.t(
          'rebano.movimiento.adentro_ovejitas',
          '¡Adentro, ovejitas!',
        );
        _bannerT = 1.2;
        for (final o in _ovejas) {
          o.estado = _Estado.corral;
        }
      }
    }
  }

  void _anotarRastro() {
    if (_rastro.isEmpty || _dist(_rastro.first, _ovi) > 0.006) {
      _rastro.insert(0, _ovi);
      if (_rastro.length > 900) _rastro.removeLast();
    }
  }

  void _moverOvejas(double dt) {
    final paso = _velocidad * dt;
    for (final o in _ovejas) {
      switch (o.estado) {
        case _Estado.entrando:
          final dir = _hacia(o.pos, o.destino);
          if (dir.distance <= paso) {
            o.pos = o.destino;
            o.estado = _Estado.libre;
            o.pausa = 0.4 + _vivo.nextDouble() * 0.6;
          } else {
            o.pos = _avanzar(o.pos, dir, paso);
            o.cara = dir.dx >= 0 ? 1 : -1;
          }
        case _Estado.libre:
          _escapar(o, dt, paso);
        case _Estado.juntada:
          // Siguen el rastro de la ovejita, en fila.
          final idx = math.min(_rastro.length - 1, 9 + o.lugar * 9);
          if (idx >= 0) {
            final meta = _rastro[idx];
            final dir = _hacia(o.pos, meta);
            if (dir.distance > 0.004) {
              o.pos = _avanzar(o.pos, dir, math.min(dir.distance, paso * 1.15));
              if (dir.dx.abs() > 0.002) o.cara = dir.dx > 0 ? 1 : -1;
            }
          }
        case _Estado.corral:
          // Primero a la puerta y después a su lugar adentro.
          final meta = o.enLaPuerta ? _lugarAdentro(o.lugar) : _puerta;
          final dir = _hacia(o.pos, meta);
          if (dir.distance <= paso) {
            o.pos = meta;
            o.enLaPuerta = true;
          } else {
            o.pos = _avanzar(o.pos, dir, paso);
            if (dir.dx.abs() > 0.002) o.cara = dir.dx > 0 ? 1 : -1;
          }
      }
    }
  }

  /// La oveja suelta se escapa de la ovejita a la misma velocidad; si está
  /// lejos, pasea o se queda pastando.
  void _escapar(_Oveja o, double dt, double paso) {
    final lejos = _dist(o.pos, _ovi);
    if (lejos < _RebanoGameState._radioEscape) {
      var dir = _hacia(_ovi, o.pos);
      if (dir.distance < 1e-4) dir = const Offset(1, 0);
      dir = dir / dir.distance;
      // Contra el borde se desliza en vez de quedarse pegada.
      if ((o.pos.dx <= _RebanoGameState._minX + 0.01 && dir.dx < 0) ||
          (o.pos.dx >= _RebanoGameState._maxX - 0.01 && dir.dx > 0)) {
        dir = Offset(
          0,
          dir.dy.abs() < 0.2 ? (o.pos.dy < 0.68 ? 1 : -1) : dir.dy,
        );
      }
      if ((o.pos.dy <= _RebanoGameState._minY + 0.01 && dir.dy < 0) ||
          (o.pos.dy >= _RebanoGameState._maxY - 0.01 && dir.dy > 0)) {
        dir = Offset(
          dir.dx.abs() < 0.2 ? (o.pos.dx < 0.5 ? 1 : -1) : dir.dx,
          0,
        );
      }
      o.pos = _enPasto(_avanzar(o.pos, dir, paso));
      if (dir.dx.abs() > 0.05) o.cara = dir.dx > 0 ? 1 : -1;
      o.pausa = 0;
      return;
    }
    if (o.pausa > 0) {
      o.pausa -= dt;
      return;
    }
    o.paseo -= dt;
    if (o.paseo <= 0) {
      final a = _vivo.nextDouble() * math.pi * 2;
      o.rumbo = Offset(math.cos(a), math.sin(a) * 0.6);
      o.paseo = 0.8 + _vivo.nextDouble() * 1.2;
      if (_vivo.nextDouble() < 0.4) o.pausa = 0.6 + _vivo.nextDouble();
    }
    o.pos = _enPasto(_avanzar(o.pos, o.rumbo, paso * 0.35));
    if (o.rumbo.dx.abs() > 0.1) o.cara = o.rumbo.dx > 0 ? 1 : -1;
  }

  /// Cerca de una oveja se mantiene el botón y el anillo se llena.
  void _juntar(double dt) {
    _cerca = null;
    if (_corral) {
      _carga = 0;
      return;
    }
    var mejor = _radioJuntar;
    for (final o in _ovejas) {
      if (o.estado != _Estado.libre && o.estado != _Estado.entrando) continue;
      if (o.pos.dx < 0 || o.pos.dx > 1) continue;
      final d = _dist(o.pos, _ovi);
      if (d < mejor) {
        mejor = d;
        _cerca = o;
      }
    }
    final o = _cerca;
    if (_apretando && o != null) {
      _carga += dt / _tiempoCarga;
      if (_carga >= 1) {
        _carga = 0;
        if (_desafio) {
          // La nueva va primera; la fila no crece sin fin: las de más atrás
          // se suman al rebaño (siguen contando).
          for (final x in _ovejas) {
            if (x.estado == _Estado.juntada) x.lugar++;
          }
          o.lugar = 0;
          _ovejas.removeWhere(
            (x) => x.estado == _Estado.juntada && x.lugar >= 24,
          );
        } else {
          o.lugar = _ovejas.where((x) => x.estado == _Estado.juntada).length;
        }
        o.estado = _Estado.juntada;
        _juntadas++;
        Marcador.instancia.sumar('oveja');
        if (_desafio) {
          _ultimaMs = ((widget.segundosDesafio - _timeLeft) * 1000).round();
        }
        unawaited(Sonidos.instance.tocar('acierto'));
        if (_desafio) {
          _banner = '¡$_juntadas!';
          _bannerT = 0.6;
        } else if (_juntadas >= _meta) {
          _abrirCorral();
        } else {
          _banner = Interfaz.f('rebano.movimiento.de', '¡{1} de {2}!', [
            _juntadas,
            _meta,
          ]);
          _bannerT = 0.7;
        }
      }
    } else {
      // Si sueltas o te alejas, baja despacito.
      _carga = math.max(0, _carga - dt * 0.35);
    }
  }

  void _abrirCorral() {
    _corral = true;
    _banner = Interfaz.t(
      'rebano.movimiento.llevalas_al_corral',
      '¡Llévalas al corral!',
    );
    _bannerT = 1.6;
    unawaited(Sonidos.instance.tocar('abrir'));
  }

  void _corralTick(double dt) {
    if (!_adentro || _cerrado) {
      if (_cerrado && _terminaT >= 0) {
        _terminaT -= dt;
        if (_terminaT < 0) {
          if (_nivel + 1 < _RebanoGameState._niveles) {
            _empezarNivel(_nivel + 1);
            _ovi = const Offset(0.5, 0.7);
          } else {
            _end(true);
          }
        }
      }
      return;
    }
    final todas = _ovejas.every(
      (o) => o.enLaPuerta && _dist(o.pos, _lugarAdentro(o.lugar)) < 0.01,
    );
    if (todas && _pasoOvi == 2 && _clock - _quietaT > 0.3) {
      _cerrado = true;
      _terminaT = 1.6;
      _banner = Interfaz.t('rebano.movimiento.completado', '¡Completado!');
      _bannerT = 1.6;
      unawaited(Sonidos.instance.tocar('cerrar'));
      unawaited(
        Sonidos.instance.tocar(
          _nivel + 1 < _RebanoGameState._niveles ? 'nivel' : 'ganar',
        ),
      );
    }
  }

  void _premiosTick(double dt) {
    if (!_corral) {
      _premioEn -= dt;
      if (_premioEn <= 0) {
        final pos = Offset(
          0.12 + _vivo.nextDouble() * 0.76,
          _RebanoGameState._minY +
              0.03 +
              _vivo.nextDouble() *
                  (_RebanoGameState._maxY - _RebanoGameState._minY - 0.06),
        );
        if (widget.lampara && !_lamparaSalio && _vivo.nextDouble() < 0.3) {
          _lamparaSalio = true;
          _premios.add(_Premio('lampara', pos, 4));
        } else {
          _premios.add(_Premio('espiga', pos, 4.5));
        }
        _premioEn = 2.5 + _vivo.nextDouble() * 2;
      }
    }
    for (final p in _premios) {
      p.edad += dt;
      if (_dist(p.pos, _ovi) < 0.07) {
        p.edad = 99;
        if (p.tipo == 'espiga') {
          _espigas++;
          Marcador.instancia.sumar('espiga');
          unawaited(Sonidos.instance.tocar('espiga'));
        } else {
          _lamps++;
          _banner = Interfaz.t(
            'rebano.movimiento.una_lampara',
            '¡Una lámpara!',
          );
          _bannerT = 1;
          unawaited(Sonidos.instance.tocar('lampara'));
        }
      }
    }
    _premios.removeWhere((p) => p.edad > p.vida);
  }
}
