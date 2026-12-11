// Aventura: moverse, saltar, pisar, chocar y juntar (cada cuadro).
part of '../aventura_game.dart';

/// Medio ancho y alto de la ovejita (en alturas de pantalla).
const _medio = 0.045;
const _alto = 0.11;

extension _AventuraFisica on _AventuraGameState {
  double get _gravedad => _datos.f('gravedad', 4.4);

  /// Velocidad: un poco más en cada nivel y acelera dentro del camino.
  double get _velocidad {
    final base = _datos.f('velocidad', 0.72);
    final porNivel = _datos.f('velocidad_por_nivel', 0.015);
    final camino = _datos.f('en_el_camino', 0.15);
    final avance = (_px / _metaX).clamp(0.0, 1.0);
    return base *
        (1 + porNivel * (widget.startLevel - 1)) *
        (1 + camino * avance);
  }

  void _saltar() {
    if (_fin || _intro) return;
    _pideSalto = 0.12;
  }

  void _soltarSalto() {
    // Salto corto si se suelta enseguida (como en Mario).
    if (_vy < -0.6) _vy *= 0.55;
  }

  void _tick(Duration ahora) {
    final dt = math.min(0.033, (ahora - _ultimo).inMicroseconds / 1e6);
    _ultimo = ahora;
    if (_fin || _caja == Size.zero || dt <= 0) return;
    _reloj += dt;
    _avisoT = math.max(0, _avisoT - dt);
    _herida = math.max(0, _herida - dt);
    _estrella = math.max(0, _estrella - dt);
    _pideSalto = math.max(0, _pideSalto - dt);
    _coyote = _enPiso ? 0.1 : math.max(0, _coyote - dt);

    // Las plataformas que se mueven llevan a la ovejita si está encima.
    for (final p in _plats) {
      final (ddx, ddy) = p.mover(_reloj);
      if (identical(p, _sobre)) {
        _px += ddx;
        _py += ddy;
      }
    }

    // Lo que hay alrededor: viento que empuja y charco que frena.
    var empuje = 0.0, freno = 0.0;
    for (final c in _cosas) {
      if (c.fuera) continue;
      final o = c.obj;
      if (o.empuja > 0 && (_px - c.x).abs() < o.ancho / 2) empuje = o.empuja;
      if (o.frena > 0 && _enPiso && (_px - c.x).abs() < o.ancho / 2) {
        freno = o.frena;
      }
    }

    // Horizontal (con paredes: los escalones se saltan).
    if (_mover != 0) _mira = _mover.toDouble();
    final dx = (_mover * _velocidad * (1 - freno) - empuje * 0.5) * dt;
    if (dx != 0) {
      final nx = math.max(-1.5, _px + dx);
      final frente = nx + _medio * dx.sign;
      final pisoFrente = _piso(frente);
      final pared =
          pisoFrente != null && pisoFrente < _py - (_enPiso ? 0.03 : 0.005);
      if (!pared) _px = nx;
    }

    // Saltar (con un instante de gracia al borde y antes de tocar el piso).
    if (_pideSalto > 0 && (_enPiso || _coyote > 0)) {
      _vy = -_datos.f('salto', 1.7);
      _pideSalto = 0;
      _coyote = 0;
      _enPiso = false;
      unawaited(Sonidos.instance.tocar('salto'));
    }

    // Vertical: piso, plataformas y animales (que impulsan).
    final antes = _py;
    _vy += _gravedad * dt;
    _py += _vy * dt;
    _enPiso = false;
    final piso = _piso(_px);
    if (piso != null && _vy >= 0 && _py >= piso && antes <= piso + 0.05) {
      _py = piso;
      _vy = 0;
      _enPiso = true;
      _seguro = _px;
    }
    _sobre = null;
    for (final p in _plats) {
      if (_px + _medio > p.x &&
          _px - _medio < p.x + p.w &&
          _vy >= 0 &&
          antes <= p.y + 0.002 &&
          _py >= p.y) {
        _py = p.y;
        _vy = 0;
        _enPiso = true;
        _sobre = p;
      }
    }
    for (final c in _cosas) {
      final o = c.obj;
      if (c.fuera || !o.animal) continue;
      final arriba = c.y - o.alto * 0.85;
      if ((c.x - _px).abs() < o.ancho / 2 &&
          _vy > 0 &&
          antes <= arriba + 0.01 &&
          _py >= arriba) {
        _py = arriba;
        _vy = -o.impulso;
        c.fase = 0;
        unawaited(Sonidos.instance.tocar('rebote'));
        Vibrar.suave();
      }
    }

    // Se cayó a un pozo o al agua: vuelve a la bandera o al último piso.
    if (_py > 1.2) {
      _golpe(forzado: true);
      _px = _pasoBandera ? _banderaX : _seguro;
      _py = (_piso(_px) ?? 0.8) - 0.3;
      _vy = 0;
    }

    _moverCosas(dt);
    _tocarCosas();

    if (_px >= _metaX) return _terminar(true);
    _redibujar(() {});
  }

  /// Animales que pasean, piedras que ruedan y rocas que caen.
  void _moverCosas(double dt) {
    for (final c in _cosas) {
      if (c.fuera) continue;
      final o = c.obj;
      c.fase += dt;
      if (o.camina > 0) {
        c.x += c.dir * o.camina * dt;
        if ((c.x - c.origen).abs() > 0.4) c.dir = -c.dir;
        final p = _piso(c.x);
        if (p == null) {
          c.dir = -c.dir;
          c.x += c.dir * o.camina * dt * 2;
        } else if (o.vuela == 0) {
          c.y = p;
        }
      }
      if (o.rueda > 0 && c.x - _px < 1.8) {
        c.x -= o.rueda * dt;
        final p = _piso(c.x);
        if (p == null) {
          c.vy += _gravedad * dt;
          c.y += c.vy * dt;
          if (c.y > 1.3) c.fuera = true;
        } else {
          c.y = p;
        }
      }
      if (o.cae && !c.cayendo && c.x - _px < 0.55 && c.x > _px - 0.2) {
        c.cayendo = true;
      }
      if (c.cayendo) {
        c.vy += _gravedad * 0.8 * dt;
        c.y += c.vy * dt;
        final p = _piso(c.x);
        if (p != null && c.y >= p) {
          c.y = p;
          c.cayendo = false;
          c.vy = 0;
          unawaited(Sonidos.instance.tocar('tuf'));
        }
        if (c.y > 1.3) c.fuera = true;
      }
    }
  }

  /// Premios que se juntan y peligros que lastiman.
  void _tocarCosas() {
    for (final c in _cosas) {
      if (c.fuera) continue;
      final o = c.obj;
      final cerca =
          (c.x - _px).abs() < (o.ancho / 2 + _medio) * 0.8 &&
          _py > c.y - o.alto &&
          _py - _alto < c.y;
      if (!cerca) continue;
      final premio = o.premio;
      if (premio != null) {
        c.fuera = true;
        _juntar(premio);
      } else if (c.id == 'bandera' && !_pasoBandera) {
        _pasoBandera = true;
        Marcador.instancia.sumar('bandera');
        unawaited(Sonidos.instance.tocar('estrella'));
        _aviso(
          Interfaz.t('aventura.bandera', '¡Bandera! Si caes, vuelves acá'),
        );
      } else if (o.dano) {
        _golpe();
      }
    }
  }

  void _juntar(String premio) {
    switch (premio) {
      case 'espiga':
        _espigas++;
        Juntables.sonar(Juntable.espiga);
      case 'talento':
        _talentos++;
        Juntables.sonar(Juntable.talento);
      case 'mana':
        // El maná da un corazón (hasta el máximo).
        _corazones = math.min(_maxCorazones, _corazones + 1);
        unawaited(Sonidos.instance.tocar('comer'));
      case 'estrella':
        _estrella = _datos.f('estrella_segundos', 6);
        unawaited(Sonidos.instance.tocar('perfecto'));
        _aviso(Interfaz.t('aventura.estrella', '¡La estrella te cuida!'));
    }
    Marcador.instancia.sumar(premio);
  }

  void _golpe({bool forzado = false}) {
    if (!forzado && (_herida > 0 || _estrella > 0)) return;
    if (_herida > 0 && forzado) {
      // Caída justo después de otro golpe: no descuenta dos veces.
      return;
    }
    Vibrar.golpe();
    // Su propio sonido (sonidos.json → herida), no el de Goliat.
    unawaited(Sonidos.instance.tocar('herida'));
    _corazones--;
    _herida = _datos.f('invencible', 1.3);
    // Un saltito hacia atrás.
    if (!forzado) _vy = -0.9;
    if (_corazones <= 0) _terminar(false);
  }
}
