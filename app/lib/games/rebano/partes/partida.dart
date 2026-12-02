// Junta tu rebaño: empezar, niveles, entrada de ovejas y final.
part of '../rebano_game.dart';

extension _RebanoPartida on _RebanoGameState {
  void _start() {
    _redibujar(() => _intro = false);
    if (_desafio) {
      _timeLeft = widget.segundosDesafio.toDouble();
      _banner = '¡Junta todas las que puedas!';
      _bannerT = 1.6;
      _porEntrar = 4;
      _entraEn = 0.3;
    } else {
      _empezarNivel(0);
    }
    _ticker.start();
  }

  void _empezarNivel(int n) {
    _nivel = n;
    final extra = math.min(3, math.max(0, widget.startLevel - 1) ~/ 3);
    final base = widget.ageLevel == 0 ? const [4, 5, 6] : const [4, 6, 8];
    _meta = base[n] + (n == 0 ? 0 : extra);
    final edad = const [1.4, 1.2, 1.0, 1.0][widget.ageLevel.clamp(0, 3)];
    _timeLeft = (25 + _meta * 4) * edad;
    _juntadas = 0;
    _ovejas.clear();
    _rastro.clear();
    _premios.clear();
    _corral = _cerrado = _adentro = false;
    _pasoOvi = 0;
    _terminaT = -1;
    _carga = 0;
    _porEntrar = _meta;
    _entraEn = 0.6;
    _banner = 'Nivel ${n + 1}: junta $_meta ovejas';
    _bannerT = 1.8;
  }

  /// Una oveja perdida entra corriendo por un costado.
  void _entraOveja() {
    final izq = _rnd.nextBool();
    final y =
        _RebanoGameState._minY +
        0.04 +
        _rnd.nextDouble() *
            (_RebanoGameState._maxY - _RebanoGameState._minY - 0.08);
    final colores = JuegosDatos.lista('rebano.colores_de_oveja');
    final color = colores.isEmpty ? '' : colores[_rnd.nextInt(colores.length)];
    final destino = Offset(
      0.15 + _rnd.nextDouble() * 0.7,
      _RebanoGameState._minY +
          0.03 +
          _rnd.nextDouble() *
              (_RebanoGameState._maxY - _RebanoGameState._minY - 0.06),
    );
    _ovejas.add(
      _Oveja(Offset(izq ? -0.08 : 1.08, y), color, destino)
        ..cara = izq ? 1.0 : -1.0,
    );
  }

  void _entrarOvejas(double dt) {
    if (_corral) return;
    if (_desafio) {
      // Sin fin: siempre hay unas cuantas sueltas.
      final sueltas = _ovejas
          .where(
            (o) => o.estado == _Estado.entrando || o.estado == _Estado.libre,
          )
          .length;
      if (sueltas < 4 && _porEntrar == 0) _porEntrar = 1;
    }
    if (_porEntrar <= 0) return;
    _entraEn -= dt;
    if (_entraEn <= 0) {
      _entraOveja();
      _porEntrar--;
      _entraEn = 0.7;
    }
  }

  void _end(bool won) {
    if (_over) return;
    _over = true;
    _ticker.stop();
    _apretando = false;
    if (_desafio) {
      _banner = '¡Juntaste $_juntadas ${_juntadas == 1 ? 'oveja' : 'ovejas'}!';
      _bannerT = 3;
      _redibujar(() {});
      final marca = MarcaDesafio(
        ms: widget.segundosDesafio * 1000,
        puntos: _juntadas,
        datos: {'ultima_ms': _ultimaMs},
      );
      Future.delayed(const Duration(milliseconds: 1400), () {
        if (mounted) widget.onDesafio!(marca);
      });
      return;
    }
    // Estrellas: una por nivel completo; sin ninguno, una si juntó alguna.
    final completos = won ? _RebanoGameState._niveles : _nivel;
    final stars = won
        ? 3
        : (completos > 0 ? completos : (_juntadas > 0 ? 1 : 0));
    _banner = won ? '¡Todo el rebaño en casa!' : '¡Se acabó el tiempo!';
    _bannerT = 3;
    _redibujar(() {});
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
}
