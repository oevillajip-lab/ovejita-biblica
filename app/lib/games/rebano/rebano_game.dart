import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/content/juegos_datos.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/resources/recursos.dart';
import '../../core/sound/sonidos.dart';
import '../../features/mascot/mascot_avatar.dart';
import '../comun/game_kit.dart';
import '../comun/side_sheep.dart';

/// Junta tu rebaño (Lucas 15:4-6). Con el joystick de la izquierda mueves a
/// tu ovejita por el pasto. Las ovejas perdidas entran corriendo y se
/// escapan de ti. Cuando estás cerca, la oveja brilla: mantén el botón de la
/// derecha hasta que se llene el anillo y queda juntada; desde ahí te sigue
/// en fila. Con todas juntas aparece el corral: entras y ellas entran
/// detrás. Siempre son 3 niveles por partida.
///
/// En un desafío es un minuto con ovejas sin fin (las mismas para los dos
/// jugadores): gana el que junta más.
class RebanoGame extends StatefulWidget {
  const RebanoGame({
    super.key,
    required this.ageLevel,
    required this.startLevel,
    required this.onRun,
    this.showIntro = true,
    this.lampara = false,
    this.semilla,
    this.segundosDesafio = 60,
    this.onDesafio,
  });

  /// El servidor sorteó una lamparita para esta partida: aparece una vez.
  final bool lampara;

  final int ageLevel;
  final int startLevel;
  final RunFinished onRun;
  final bool showIntro;

  /// Desafío: las mismas ovejas para los dos jugadores.
  final int? semilla;

  /// Duración del desafío.
  final int segundosDesafio;

  /// Si está, es un desafío: termina con las ovejas juntadas.
  final DesafioTerminado? onDesafio;

  @override
  State<RebanoGame> createState() => _RebanoGameState();
}

enum _Estado { entrando, libre, juntada, corral }

class _Oveja {
  _Oveja(this.pos, this.color, this.destino);
  Offset pos;
  final String color; // '', 'crema', 'gris'
  Offset destino; // a dónde corre al entrar
  _Estado estado = _Estado.entrando;
  double cara = 1;
  int lugar = 0; // puesto en la fila
  double pausa = 0; // se queda pastando un ratito
  double paseo = 0;
  Offset rumbo = Offset.zero;
  bool enLaPuerta = false; // ya pasó la entrada del corral
}

class _Premio {
  _Premio(this.tipo, this.pos, this.vida);
  final String tipo; // espiga, lampara
  final Offset pos;
  double vida, edad = 0;
}

class _RebanoGameState extends State<RebanoGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);

  /// Las ovejas que salen (posición y color): con semilla en un desafío.
  late final math.Random _rnd = math.Random(widget.semilla);

  /// Lo que depende de cómo juega cada uno (escapes, premios).
  final _vivo = math.Random();
  Size _size = Size.zero;
  Duration _last = Duration.zero;

  bool _intro = true, _over = false;
  double _clock = 0;
  double _timeLeft = 0;
  int _espigas = 0, _lamps = 0;
  bool _lamparaSalio = false;
  String? _banner;
  double _bannerT = 0;

  // Niveles de la partida (siempre 3).
  static const _niveles = 3;
  int _nivel = 0;
  int _meta = 4;
  int _porEntrar = 0;
  double _entraEn = 0;
  int _juntadas = 0; // en este nivel (o en todo el desafío)

  /// Desafío: milisegundos en que se juntó la última oveja (desempata).
  int _ultimaMs = 0;

  Offset _ovi = const Offset(0.5, 0.7);
  double _cara = 1;
  bool _moviendo = false;
  final List<Offset> _rastro = [];
  final List<_Oveja> _ovejas = [];
  final List<_Premio> _premios = [];
  double _premioEn = 3;

  // Controles.
  int? _dedoJoy, _dedoBoton;
  Offset _joy = Offset.zero; // -1..1
  bool _apretando = false;
  double _carga = 0; // 0..1
  _Oveja? _cerca;

  // Corral.
  bool _corral = false, _cerrado = false, _adentro = false;
  int _pasoOvi = 0; // 0 va a la puerta, 1 va adentro, 2 quieta
  double _quietaT = 0, _terminaT = -1;

  bool get _desafio => widget.onDesafio != null;

  // Medidas del corral (contenido: juegos.json, rebano.corral).
  double get _corralAncho =>
      JuegosDatos.numero('rebano.corral.ancho', 0.62).clamp(0.3, 0.9);
  double get _corralArriba =>
      JuegosDatos.numero('rebano.corral.arriba', 0.5).clamp(0.4, 0.75);
  static const _corralProp = 253 / 420;

  /// Punto del corral en coordenadas de la pantalla (0..1) a partir de un
  /// punto de la imagen (0..1).
  Offset _enCorral(double ix, double iy) {
    if (_size == Size.zero) return const Offset(0.5, 0.7);
    final ancho = _corralAncho;
    final alto = ancho * _corralProp * _size.width / _size.height;
    return Offset(0.5 - ancho / 2 + ix * ancho, _corralArriba + iy * alto);
  }

  Offset get _puerta => _enCorral(
    JuegosDatos.numero('rebano.corral.puerta_x', 0.65),
    JuegosDatos.numero('rebano.corral.puerta_y', 0.95),
  );

  Offset get _lugarOvi => _enCorral(
    JuegosDatos.numero('rebano.corral.ovi_x', 0.6),
    JuegosDatos.numero('rebano.corral.ovi_y', 0.66),
  );

  double get _corralAbajo => _enCorral(0, 1).dy;

  /// Lugar de cada oveja adentro del corral.
  Offset _lugarAdentro(int i) {
    const cols = 4;
    final col = i % cols, fila = (i ~/ cols) % 3;
    return _enCorral(
      0.38 + col * 0.11 + (fila.isOdd ? 0.05 : 0),
      0.5 + fila * 0.09,
    );
  }

  // Velocidad de la ovejita (las perdidas corren igual), en anchos/segundo.
  double get _velocidad =>
      const [0.34, 0.38, 0.42, 0.44][widget.ageLevel.clamp(0, 3)];

  // Distancias en anchos de pantalla.
  static const _radioEscape = 0.34;
  double get _radioJuntar =>
      const [0.27, 0.25, 0.23, 0.22][widget.ageLevel.clamp(0, 3)];
  double get _tiempoCarga =>
      const [0.8, 1.0, 1.15, 1.25][widget.ageLevel.clamp(0, 3)];

  // Pasto donde se camina.
  static const _minX = 0.05, _maxX = 0.95, _minY = 0.47, _maxY = 0.84;

  @override
  void initState() {
    super.initState();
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
    setState(() => _intro = false);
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
    final y = _minY + 0.04 + _rnd.nextDouble() * (_maxY - _minY - 0.08);
    final colores = JuegosDatos.lista('rebano.colores_de_oveja');
    final color = colores.isEmpty ? '' : colores[_rnd.nextInt(colores.length)];
    final destino = Offset(
      0.15 + _rnd.nextDouble() * 0.7,
      _minY + 0.03 + _rnd.nextDouble() * (_maxY - _minY - 0.06),
    );
    _ovejas.add(
      _Oveja(Offset(izq ? -0.08 : 1.08, y), color, destino)
        ..cara = izq ? 1.0 : -1.0,
    );
  }

  // --- Medidas -------------------------------------------------------------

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

  Offset _enPasto(Offset p) =>
      Offset(p.dx.clamp(_minX, _maxX), p.dy.clamp(_minY, _maxY));

  // --- Controles -----------------------------------------------------------

  double get _radioJoy => _size.shortestSide * 0.13;
  Offset get _centroJoy =>
      Offset(_radioJoy * 1.5, _size.height - _radioJoy * 1.6);
  double get _radioBoton => _size.shortestSide * 0.12;
  Offset get _centroBoton =>
      Offset(_size.width - _radioBoton * 1.65, _size.height - _radioJoy * 1.6);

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

  void _dedoMueve(PointerMoveEvent e) {
    if (e.pointer == _dedoJoy) _moverJoy(e.localPosition);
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

  void _moverJoy(Offset p) {
    final d = (p - _centroJoy) / _radioJoy;
    _joy = d.distance > 1 ? d / d.distance : d;
  }

  // --- Juego ---------------------------------------------------------------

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
    setState(() {});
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
        _banner = '¡Adentro, ovejitas!';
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
    if (lejos < _radioEscape) {
      var dir = _hacia(_ovi, o.pos);
      if (dir.distance < 1e-4) dir = const Offset(1, 0);
      dir = dir / dir.distance;
      // Contra el borde se desliza en vez de quedarse pegada.
      if ((o.pos.dx <= _minX + 0.01 && dir.dx < 0) ||
          (o.pos.dx >= _maxX - 0.01 && dir.dx > 0)) {
        dir = Offset(
          0,
          dir.dy.abs() < 0.2 ? (o.pos.dy < 0.68 ? 1 : -1) : dir.dy,
        );
      }
      if ((o.pos.dy <= _minY + 0.01 && dir.dy < 0) ||
          (o.pos.dy >= _maxY - 0.01 && dir.dy > 0)) {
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
          _banner = '¡$_juntadas de $_meta!';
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
    _banner = '¡Llévalas al corral!';
    _bannerT = 1.6;
    unawaited(Sonidos.instance.tocar('abrir'));
  }

  void _corralTick(double dt) {
    if (!_adentro || _cerrado) {
      if (_cerrado && _terminaT >= 0) {
        _terminaT -= dt;
        if (_terminaT < 0) {
          if (_nivel + 1 < _niveles) {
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
      _banner = '¡Completado!';
      _bannerT = 1.6;
      unawaited(Sonidos.instance.tocar('cerrar'));
      unawaited(
        Sonidos.instance.tocar(_nivel + 1 < _niveles ? 'nivel' : 'ganar'),
      );
    }
  }

  void _premiosTick(double dt) {
    if (!_corral) {
      _premioEn -= dt;
      if (_premioEn <= 0) {
        final pos = Offset(
          0.12 + _vivo.nextDouble() * 0.76,
          _minY + 0.03 + _vivo.nextDouble() * (_maxY - _minY - 0.06),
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
          unawaited(Sonidos.instance.tocar('espiga'));
        } else {
          _lamps++;
          _banner = '¡Una lámpara!';
          _bannerT = 1;
          unawaited(Sonidos.instance.tocar('lampara'));
        }
      }
    }
    _premios.removeWhere((p) => p.edad > p.vida);
  }

  void _end(bool won) {
    if (_over) return;
    _over = true;
    _ticker.stop();
    _apretando = false;
    if (_desafio) {
      _banner = '¡Juntaste $_juntadas ${_juntadas == 1 ? 'oveja' : 'ovejas'}!';
      _bannerT = 3;
      setState(() {});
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
    final completos = won ? _niveles : _nivel;
    final stars = won
        ? 3
        : (completos > 0 ? completos : (_juntadas > 0 ? 1 : 0));
    _banner = won ? '¡Todo el rebaño en casa!' : '¡Se acabó el tiempo!';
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

  // --- Dibujo --------------------------------------------------------------

  Widget _at(
    Offset p,
    double size,
    Widget child, {
    double anchorY = 1,
    Key? key,
  }) => Positioned(
    key: key,
    left: p.dx * _size.width - size / 2,
    top: p.dy * _size.height - size * anchorY,
    width: size,
    height: size,
    child: child,
  );

  Widget _flip(double face, Widget child) =>
      face < 0 ? Transform.flip(flipX: true, child: child) : child;

  /// El corral (o solo su frente, que tapa a las ovejas que están adentro).
  Widget _corralImagen({required bool frente}) {
    final ancho = _corralAncho * _size.width;
    final nombre = _cerrado ? 'corral-cerrado' : 'corral-abierto';
    final img = spr(frente ? '$nombre-frente' : nombre, fit: BoxFit.fill);
    return Positioned(
      key: ValueKey(frente ? 'corral-frente' : 'corral'),
      left: (0.5 - _corralAncho / 2) * _size.width,
      top: _corralArriba * _size.height,
      width: ancho,
      height: ancho * _corralProp,
      child: frente
          ? img
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.4, end: 1),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutBack,
              builder: (context, s, ch) => Transform.scale(
                scale: s,
                alignment: Alignment.bottomCenter,
                child: ch,
              ),
              child: img,
            ),
    );
  }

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
            Icons.sports_esports_rounded,
            'Mueve a tu ovejita con el círculo de la izquierda.',
          ),
          (
            Icons.touch_app_rounded,
            'Cerca de una oveja, mantén el botón hasta llenar el anillo.',
          ),
          (Icons.pets_rounded, 'Las ovejas juntadas te siguen en fila.'),
          (Icons.home_rounded, 'Con todas, entra al corral. ¡Son 3 niveles!'),
        ],
        onStart: _start,
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        _size = Size(box.maxWidth, box.maxHeight);
        final w = _size.width;
        final tamOveja = w * 0.14;
        final quieta = _pasoOvi == 2;
        final items = <(double, Widget)>[];

        // Aura de la oveja que se puede juntar.
        final cerca = _cerca;
        if (cerca != null) {
          final latido = 0.5 + 0.5 * math.sin(_clock * 6);
          items.add((
            cerca.pos.dy - 0.0001,
            Positioned(
              key: const ValueKey('aura'),
              left: cerca.pos.dx * w - tamOveja * 0.55,
              top: cerca.pos.dy * _size.height - tamOveja * 0.2,
              width: tamOveja * 1.1,
              height: tamOveja * 0.36,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.rectangle,
                  borderRadius: BorderRadius.all(
                    Radius.elliptical(tamOveja * 0.55, tamOveja * 0.18),
                  ),
                  color: Color.lerp(
                    const Color(0x55FFF3A0),
                    const Color(0x99FFE45C),
                    _carga,
                  ),
                  border: Border.all(
                    color: Color.fromRGBO(255, 214, 64, 0.5 + 0.4 * latido),
                    width: 2,
                  ),
                ),
              ),
            ),
          ));
        }

        for (final o in _ovejas) {
          final quietaAdentro =
              o.estado == _Estado.corral &&
              o.enLaPuerta &&
              _dist(o.pos, _lugarAdentro(o.lugar)) < 0.01;
          final pose = quietaAdentro
              ? 1
              : 1 + ((_clock * 7 + o.pos.dx * 10).floor() % 3);
          final img = o.color.isEmpty ? 'oveja-$pose' : 'oveja-${o.color}';
          final salto = o.color.isEmpty || quietaAdentro
              ? 0.0
              : (math.sin(_clock * 14 + o.pos.dx * 9).abs() * 6);
          items.add((
            o.pos.dy,
            _at(
              o.pos - Offset(0, salto / _size.height),
              tamOveja,
              _flip(-o.cara, spr(img, alignment: Alignment.bottomCenter)),
              key: ObjectKey(o),
            ),
          ));
        }
        for (final p in _premios) {
          final fade = (1 - (p.edad - p.vida + 0.6) / 0.6).clamp(0.0, 1.0);
          items.add((
            p.pos.dy,
            _at(
              p.pos + Offset(0, math.sin(_clock * 5) * 0.01),
              w * 0.1,
              Opacity(
                opacity: fade,
                child: p.tipo == 'espiga'
                    ? spr('premio-espiga', dir: 'assets/juegos/honda')
                    : Image(
                        image: Recursos.instance.imagen(
                          'assets/juegos/objetos/lampara.png',
                        ),
                      ),
              ),
              key: ObjectKey(p),
            ),
          ));
        }
        items.add((
          _ovi.dy,
          _at(
            _ovi,
            w * 0.19,
            SideSheep(
              characterId: c,
              // Adentro del corral se queda quieta (sin moverse).
              t: quieta ? _quietaT : _clock,
              pose: _moviendo ? SidePose.run : SidePose.idle,
              faceRight: _cara >= 0,
            ),
            key: const ValueKey('ovi'),
          ),
        ));
        if (_corral) {
          // Lo de atrás del corral va antes que las ovejas que están adentro;
          // el frente las tapa.
          items.add((_enCorral(0, 0.3).dy, _corralImagen(frente: false)));
          items.add((_corralAbajo, _corralImagen(frente: true)));
        }
        items.sort((a, b) => a.$1.compareTo(b.$1));

        final juntadasTexto = _desafio ? '$_juntadas' : '$_juntadas/$_meta';
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _dedoAbajo,
          onPointerMove: _dedoMueve,
          onPointerUp: (e) => _dedoArriba(e.pointer),
          onPointerCancel: (e) => _dedoArriba(e.pointer),
          child: ClipRect(
            child: Stack(
              children: [
                Positioned.fill(child: FieldSky(t: _clock)),
                Positioned(
                  left: 0,
                  right: 0,
                  top: _size.height * 0.4,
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
                for (final it in items) it.$2,
                _Joystick(centro: _centroJoy, radio: _radioJoy, palanca: _joy),
                _BotonJuntar(
                  centro: _centroBoton,
                  radio: _radioBoton,
                  carga: _carga,
                  listo: _cerca != null,
                  apretado: _apretando,
                  latido: math.sin(_clock * 6),
                ),
                Positioned(
                  left: 8,
                  right: 8,
                  top: 8,
                  child: Row(
                    children: [
                      HudChip(
                        icon: spr('oveja-1'),
                        text: juntadasTexto,
                        width: 88,
                      ),
                      if (!_desafio) ...[
                        const SizedBox(width: 6),
                        HudChip(
                          icon: spr(
                            'premio-espiga',
                            dir: 'assets/juegos/honda',
                          ),
                          text: '$_espigas',
                        ),
                      ],
                      const Spacer(),
                      if (!_desafio) ...[
                        _Niveles(hechos: _nivel + (_cerrado ? 1 : 0)),
                        const SizedBox(width: 6),
                      ],
                      HudChip(
                        icon: const Icon(Icons.timer_rounded, size: 20),
                        text: _desafio
                            ? relojTexto(_timeLeft.ceilToDouble())
                            : '${_timeLeft.ceil()}',
                        width: _desafio ? 84 : 70,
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

/// Joystick: un círculo blanco con la palanquita.
class _Joystick extends StatelessWidget {
  const _Joystick({
    required this.centro,
    required this.radio,
    required this.palanca,
  });

  final Offset centro;
  final double radio;
  final Offset palanca;

  @override
  Widget build(BuildContext context) => Positioned(
    left: centro.dx - radio,
    top: centro.dy - radio,
    width: radio * 2,
    height: radio * 2,
    child: IgnorePointer(
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0x33FFFFFF),
                border: Border.all(color: const Color(0xCCFFFFFF), width: 3),
              ),
            ),
          ),
          Positioned(
            left: radio * (1 + palanca.dx * 0.55) - radio * 0.42,
            top: radio * (1 + palanca.dy * 0.55) - radio * 0.42,
            width: radio * 0.84,
            height: radio * 0.84,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xEEFFFFFF),
                boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 6)],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Botón para juntar: se resalta cuando hay una oveja cerca y el anillo de
/// energía se llena mientras lo mantienes.
class _BotonJuntar extends StatelessWidget {
  const _BotonJuntar({
    required this.centro,
    required this.radio,
    required this.carga,
    required this.listo,
    required this.apretado,
    required this.latido,
  });

  final Offset centro;
  final double radio;
  final double carga;
  final bool listo;
  final bool apretado;
  final double latido;

  @override
  Widget build(BuildContext context) {
    final escala = apretado ? 0.92 : (listo ? 1 + 0.04 * latido : 1.0);
    return Positioned(
      left: centro.dx - radio * 1.25,
      top: centro.dy - radio * 1.25,
      width: radio * 2.5,
      height: radio * 2.5,
      child: IgnorePointer(
        child: Transform.scale(
          scale: escala,
          child: CustomPaint(
            painter: _AnilloPainter(carga: carga, listo: listo),
            child: Padding(
              padding: EdgeInsets.all(radio * 0.25),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: listo
                      ? const Color(0xFFFFF6CF)
                      : const Color(0xCCFFFFFF),
                  border: Border.all(
                    color: listo
                        ? const Color(0xFFF2B630)
                        : const Color(0xFF8D7A66),
                    width: 3,
                  ),
                  boxShadow: listo
                      ? const [
                          BoxShadow(color: Color(0x88FFD54F), blurRadius: 14),
                        ]
                      : null,
                ),
                child: Padding(
                  padding: EdgeInsets.all(radio * 0.28),
                  child: Opacity(
                    opacity: listo ? 1 : 0.55,
                    child: spr('oveja-1'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnilloPainter extends CustomPainter {
  _AnilloPainter({required this.carga, required this.listo});

  final double carga;
  final bool listo;

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 5;
    canvas.drawCircle(
      centro,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..color = listo ? const Color(0x66FFFFFF) : const Color(0x33FFFFFF),
    );
    if (carga <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: centro, radius: r),
      -math.pi / 2,
      math.pi * 2 * carga.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..shader = const SweepGradient(
          colors: [Color(0xFFFFE066), Color(0xFFFFB300), Color(0xFFFFE066)],
        ).createShader(Rect.fromCircle(center: centro, radius: r)),
    );
  }

  @override
  bool shouldRepaint(_AnilloPainter old) =>
      old.carga != carga || old.listo != listo;
}

/// Los 3 niveles de la partida: llenos los que ya se completaron.
class _Niveles extends StatelessWidget {
  const _Niveles({required this.hechos});

  final int hechos;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xEEFFFBF0),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF5D4037), width: 2),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < hechos
                    ? const Color(0xFFFFC93C)
                    : const Color(0xFFE6DCCB),
                border: Border.all(color: const Color(0xFF5D4037), width: 1.5),
              ),
            ),
          ),
      ],
    ),
  );
}
