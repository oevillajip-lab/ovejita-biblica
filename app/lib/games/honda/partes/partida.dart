// Honda: armar cada nivel, empezar, disparar y terminar.
part of '../honda_game.dart';

extension _HondaPartida on _HondaGameState {
  void _buildLevel() {
    _bricks.clear();
    _bits.clear();
    _rocks.clear();
    _pedazos.clear();
    final l = _stage;
    final mats = [
      if (l >= 6) 'bronce',
      if (l >= 3) 'madera',
      'piedra',
      'arenisca',
      'barro',
    ];
    const hitsFor = {
      'bronce': 4,
      'madera': 2,
      'piedra': 2,
      'arenisca': 1,
      'barro': 1,
    };
    final rows = math.min(7, 2 + (l + 1) ~/ 2);
    const cols = 6;
    final bw = _w / cols, bh = _h * 0.042;
    final top = _platY + _h * 0.035;
    final pattern = l % 4; // 0 lleno, 1 pirámide, 2 zigzag, 3 con huecos
    final cells = <(int, int)>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final keep = switch (pattern) {
          1 => (c - 2.5).abs() <= rows - r - 0.5,
          2 => (r + c).isEven || r == 0,
          3 => !(r.isOdd && (c == 1 || c == 4)),
          _ => true,
        };
        if (keep) cells.add((r, c));
      }
    }
    // Corazones al azar entre el mínimo y el máximo de juegos.json, y la
    // lamparita (si salió en el sorteo) en otra roca del primer nivel.
    final rango = JuegosDatos.numeros('honda.corazones');
    final minimo = rango.isNotEmpty ? rango.first : 1;
    final maximo = rango.length > 1 ? rango[1] : minimo;
    final cuantos =
        (minimo + _rndNivel.nextInt(math.max(1, maximo - minimo + 1))).clamp(
          0,
          cells.length,
        );
    final orden = [for (var i = 0; i < cells.length; i++) i]
      ..shuffle(_rndNivel);
    final corazones = orden.take(cuantos).toSet();
    int? lamparaEn;
    if (widget.lampara && !_lamparaPuesta && orden.length > cuantos) {
      lamparaEn = orden[cuantos];
      _lamparaPuesta = true;
    }
    for (var i = 0; i < cells.length; i++) {
      final (r, c) = cells[i];
      final mat = mats[r % mats.length];
      _bricks.add(
        _Brick(
          Rect.fromLTWH(c * bw + 2, top + r * (bh + 3), bw - 4, bh),
          mat,
          (widget.level == 0 ? 1 : hitsFor[mat]!) * _dureza,
          heart: corazones.contains(i),
          lampara: i == lamparaEn,
        ),
      );
    }
    _gHp = math.min(9, 2 + l ~/ 2 + (widget.level >= 2 ? 1 : 0)) * _dureza;
    if (_boss) _gHp *= 1.6;
    _gx = 0.5;
    _gy = 0;
    _gVy = 0;
    _gRot = 0;
    _g = _GAction.walk;
    _gFace = 'goliat-cara-enojado';
    _gBlink = 0;
    _gNext = 2.5;
    _stones.clear();
    _warned = false;
  }

  void _start() {
    _redibujar(() {
      _intro = false;
      _banner = _boss
          ? Interfaz.f(
              'honda.partida.goliat_furioso_nivel',
              '¡Goliat furioso! Nivel {1}',
              [_stage],
            )
          : Interfaz.f('honda.partida.nivel', 'Nivel {1}', [_stage]);
      _bannerT = 1.4;
      // Piedra floja para este nivel: se avisa (igual se juega).
      if (!_desafio && _piedraNivel < _stage) {
        _banner = Interfaz.f(
          'honda.partida.piedra_floja',
          '{1}\nTu piedra es nivel {2}: para este nivel conviene nivel {3}',
          [_banner, _piedraNivel, _stage],
        );
        _bannerT = 2.6;
      }
    });
    _ticker.start();
  }

  void _hold(int d) {
    _holdDir = d;
    if (d == 0) _oviTarget = _ovi;
  }

  void _shoot() {
    // Una piedra a la vez: hay que alinearse y apuntar.
    if (_over || _intro || _entry < _HondaGameState._entryLen || _cool > 0) {
      return;
    }
    if (_stones.isNotEmpty) return;
    if (_g == _GAction.fall || _aturdida > 0) return;
    _tiradas++;
    _cool = (0.42 - widget.stoneTier * 0.04).clamp(0.22, 0.42);
    _pull = 1;
    _stones.add(Offset(_ovi * _w, _slingY - 10));
    unawaited(Sonidos.instance.tocar('lanzar'));
  }

  void _levelDone() {
    _wins++;
    Marcador.instancia.sumar('goliat');
    if (_desafio) {
      _puntos += _dato('nivel', 50);
    } else if (_stage >= _lastStage) {
      return _end();
    }
    _stage++;
    _buildLevel();
    _banner = _boss
        ? Interfaz.f(
            'honda.partida.goliat_furioso_nivel_2',
            '¡Goliat furioso! Nivel {1}',
            [_stage],
          )
        : Interfaz.f(
            'honda.partida.goliat_cayo_nivel',
            '¡Goliat cayó! Nivel {1}',
            [_stage],
          );
    _bannerT = 2;
  }

  void _end() {
    if (_over) return;
    _over = true;
    _ticker.stop();
    final desafio = widget.onDesafio;
    if (desafio != null) {
      _banner = Interfaz.f(
        'honda.partida.tiempo_puntos',
        '¡Tiempo! {1} puntos',
        [_puntos],
      );
      _bannerT = 3;
      _redibujar(() {});
      final marca = MarcaDesafio(
        ms: _dato('segundos', 60) * 1000,
        puntos: _puntos,
        extra: _tiradas,
        datos: {'golpes': _golpes, 'pedradas': _pedradas},
      );
      Future.delayed(const Duration(milliseconds: 1600), () {
        if (mounted) desafio(marca);
      });
      return;
    }
    final stars = _hearts <= 0 ? math.min(2, _wins) : 3;
    _banner = _hearts <= 0
        ? Interfaz.f(
            'honda.partida.casi_venciste_a_goliat',
            '¡Casi! Venciste a Goliat {1} {2}',
            [_wins, _wins == 1 ? 'vez' : 'veces'],
          )
        : Interfaz.t(
            'honda.partida.venciste_a_goliat_como_david',
            '¡Venciste a Goliat como David!',
          );
    _bannerT = 3;
    _redibujar(() {});
    final reached = _hearts > 0 ? _stage + 1 : _stage;
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (!mounted) return;
      if (widget.onRun != null) {
        widget.onRun!(
          stars,
          level: reached,
          espigas: _espigas,
          talentos: _wins,
          lamps: _lamparaAtrapada ? 1 : 0,
          // Para los logros de hazaña: «sin que la piedra te toque», «sin
          // perder un corazón» (se arman desde el servidor).
          datos: {
            'golpes': _golpes,
            'pedradas': _pedradas,
            'corazones': _hearts,
          },
        );
      } else {
        widget.onFinish(stars);
      }
    });
  }
}
