import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/juegos_datos.dart';
import '../../core/sound/sonidos.dart';
import '../../core/ui/game_image.dart';
import '../comun/game_common.dart';
import '../comun/juntables.dart';
import '../comun/side_sheep.dart';
import '../../core/interfaz/interfaz.dart';

/// Niños: la ovejita corre sola; con un toque da un salto largo y suave.
/// Junta premios y esquiva los obstáculos (chocar hace tropezar y pierde un
/// premio). Dura un tiempo fijo y va cada vez más rápido. Las espigas y los
/// talentos son los oficiales del juego y se cobran al terminar la parada.
class CarreraGame extends StatefulWidget {
  const CarreraGame({
    super.key,
    required this.config,
    required this.easy,
    required this.characterId,
    required this.onFinish,
    this.challenge = false,
    this.alJuntar,
  });

  /// Se juntó una espiga o un talento (la parada lo cobra al terminar).
  final AlJuntar? alJuntar;

  final Map<String, dynamic> config;
  final bool easy;
  final String characterId;
  final GameFinished onFinish;

  /// Desafío final de la zona: más largo y más rápido.
  final bool challenge;

  @override
  State<CarreraGame> createState() => _CarreraGameState();
}

class _Thing {
  _Thing(this.asset, this.obstacle, this.x, this.y, {this.juntable});

  final String asset;
  final bool obstacle;

  /// Espiga o talento oficial (si no, un premio de adorno de la zona).
  final Juntable? juntable;
  double x; // en anchos de pantalla
  final double y; // 0 = suelo, 1 = altura de salto
  bool done = false;
}

class _CarreraGameState extends State<CarreraGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _rnd = math.Random();
  late final List<String> _obstacles = (widget.config['obstaculos'] as List)
      .cast<String>();

  /// Premios de adorno de la zona (estrellas...). Los que son la espiga o el
  /// talento salen con su dibujo oficial (recolectar.alias).
  late final List<String> _prizes = [
    for (final p in (widget.config['premios'] as List? ?? const []))
      if (Juntables.deDibujo('$p') == null) '$p',
  ];

  /// Un premio: casi siempre espiga, a veces un adorno de la zona y muy de
  /// vez en cuando un talento.
  _Thing _prize(double x, double y) {
    if (_prizes.isNotEmpty && _rnd.nextDouble() < 0.3) {
      return _Thing(_prizes[_rnd.nextInt(_prizes.length)], false, x, y);
    }
    return _Thing('', false, x, y, juntable: Juntables.sortear(_rnd));
  }

  late final double _duration = widget.challenge
      ? 100
      : (widget.easy ? 60 : 75);

  /// Velocidad al empezar (anchos de pantalla por segundo); llega al doble.
  late final double _speed = widget.easy ? 0.26 : 0.32;

  /// Premios para 3 estrellas.
  late final int _goal = widget.challenge ? 30 : (widget.easy ? 16 : 22);

  // Salto largo y suave: ~1,2 s en el aire.
  static const _jumpSpeed = 2.7;
  static const _gravity = 4.5;

  final List<_Thing> _things = [];
  double _elapsed = 0;
  double _scroll = 0;
  double _jumpY = 0; // altura actual (0 a ~1.2)
  double _jumpV = 0;
  double _spawnIn = 1.2;
  double _stumble = 0;
  int _hits = 0;
  int _collected = 0;
  double _jumpBuffer = 0;
  Duration _last = Duration.zero;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _jump() {
    if (_finished) return;
    if (_jumpY <= 0.001) {
      _jumpV = _jumpSpeed;
      unawaited(Sonidos.instance.tocar('salto'));
    } else {
      // Tocó un poco antes de caer: salta apenas toque el suelo.
      _jumpBuffer = 0.25;
    }
  }

  double get _pace => (_elapsed / _duration).clamp(0.0, 1.0);

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    if (_finished) return;
    _elapsed += dt;
    final speed = _speed * (1 + _pace) * (_stumble > 0 ? 0.6 : 1);
    _scroll += speed * dt;
    _stumble = math.max(0, _stumble - dt);
    _jumpBuffer = math.max(0, _jumpBuffer - dt);

    // Salto con gravedad suave.
    if (_jumpV != 0 || _jumpY > 0) {
      _jumpY += _jumpV * dt;
      _jumpV -= _gravity * dt;
      if (_jumpY <= 0) {
        _jumpY = 0;
        _jumpV = 0;
        if (_jumpBuffer > 0) {
          _jumpBuffer = 0;
          _jumpV = _jumpSpeed;
          unawaited(Sonidos.instance.tocar('salto'));
        }
      }
    }

    _spawnIn -= dt;
    if (_spawnIn <= 0) {
      if (_rnd.nextDouble() < 0.6) {
        _things.add(
          _Thing(_obstacles[_rnd.nextInt(_obstacles.length)], true, 1.1, 0),
        );
        if (_rnd.nextBool()) _things.add(_prize(1.1, 0.9));
      } else {
        for (var i = 0; i < 3; i++) {
          _things.add(_prize(1.1 + i * 0.12, _rnd.nextBool() ? 0 : 0.7));
        }
      }
      // Siempre queda lugar para caer y volver a saltar.
      _spawnIn =
          (widget.easy ? 2.4 : 2.0) - 0.5 * _pace + _rnd.nextDouble() * 0.8;
    }

    for (final t in _things) {
      t.x -= speed * dt;
      // La ovejita está en x = 0.22.
      // Los obstáculos tienen un margen generoso: solo chocan si la
      // ovejita está casi en el suelo y justo encima.
      if (!t.done && t.obstacle && (t.x - 0.22).abs() < 0.045) {
        if (_jumpY < 0.22) {
          t.done = true;
          _stumble = 0.7;
          _hits++;
          unawaited(Sonidos.instance.tocar('tuf'));
          if (!widget.easy) _collected = math.max(0, _collected - 1);
        }
      } else if (!t.done && !t.obstacle && (t.x - 0.22).abs() < 0.08) {
        final high = _jumpY > 0.35;
        if ((t.y > 0.4) == high) {
          t.done = true;
          _collected++;
          final j = t.juntable;
          if (j != null) {
            Juntables.sonar(j);
            widget.alJuntar?.call(j);
          } else {
            unawaited(Sonidos.instance.tocar('premio'));
          }
        }
      }
    }
    _things.removeWhere((t) => t.x < -0.2 || (t.done && !t.obstacle));
    if (_elapsed >= _duration) _finish();
    setState(() {});
  }

  void _finish() {
    _finished = true;
    _ticker.stop();
    final ratio = _collected / _goal;
    final stars = ratio >= 1 && _hits <= 3
        ? 3
        : (ratio >= 0.55 ? 2 : (ratio >= 0.2 ? 1 : 0));
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) widget.onFinish(stars);
    });
  }

  @override
  Widget build(BuildContext context) {
    final left = math.max(0, (_duration - _elapsed).ceil());
    final pose = _stumble > 0
        ? 'tropezar'
        : _jumpY > 0.05
        ? 'saltar'
        : ((_elapsed * 8).floor().isEven ? 'correr-1' : 'correr-2');
    return Column(
      children: [
        GamePrompt(
          widget.config['pedido'] as String,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$_collected',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2E7D32),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Row(
            children: [
              const Icon(Icons.timer_rounded),
              const SizedBox(width: 6),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: 1 - _pace,
                    minHeight: 12,
                    backgroundColor: const Color(0xE6FFFFFF),
                    color: left <= 10
                        ? const Color(0xFFE53935)
                        : const Color(0xFF43A047),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth - 24;
              final h = box.maxHeight - 12;
              // El suelo y el tamaño de los obstáculos salen del contenido
              // (juegos.json → carrera): apoyados en el camino, no flotando.
              final ground = h * JuegosDatos.numero('carrera.suelo', 0.9);
              final sheep = w * 0.28;
              final obstacle =
                  w * JuegosDatos.numero('carrera.obstaculo', 0.26);
              final prize = w * 0.13;
              final jumpPx = h * 0.42;
              final bgW = h * 3; // fondos 3:1
              final offset = (_scroll * w) % bgW;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) => _jump(),
                child: Container(
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      for (var i = 0; i < (w / bgW).ceil() + 2; i++)
                        Positioned(
                          left: i * bgW - offset,
                          top: 0,
                          width: bgW + 1,
                          height: h,
                          child: GameImage(
                            widget.config['fondo'] as String,
                            fit: BoxFit.fill,
                          ),
                        ),
                      for (final t in _things)
                        Positioned(
                          left: t.x * w - (t.obstacle ? obstacle : prize) / 2,
                          top:
                              ground -
                              (t.obstacle ? obstacle : prize) -
                              t.y * jumpPx * 0.8,
                          width: t.obstacle ? obstacle : prize,
                          height: t.obstacle ? obstacle : prize,
                          child: Opacity(
                            opacity: t.done ? 0.4 : 1,
                            child: switch (t.juntable) {
                              final j? => Juntables.icono(j, prize),
                              null => GameImage(
                                gameAsset(t.asset),
                                // Apoyado abajo: sobre el suelo.
                                alignment: Alignment.bottomCenter,
                              ),
                            },
                          ),
                        ),
                      Positioned(
                        left: 0.22 * w - sheep / 2,
                        top: ground - sheep * 0.7 - _jumpY * jumpPx,
                        width: sheep,
                        height: sheep * 0.7,
                        child: pose == 'tropezar'
                            ? GameImage(
                                gameAsset(
                                  'carrera/${widget.characterId}/$pose',
                                ),
                              )
                            : SideSheep(
                                characterId: widget.characterId,
                                t: _elapsed,
                                pose: pose == 'saltar'
                                    ? SidePose.jump
                                    : SidePose.run,
                              ),
                      ),
                      if (_elapsed < 2.5)
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 16,
                          child: Center(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Color(0xE6FFFFFF),
                                borderRadius: BorderRadius.all(
                                  Radius.circular(14),
                                ),
                              ),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                child: Text(
                                  Interfaz.t(
                                    'carrera.carrera_game.toca_la_pantalla_para_saltar',
                                    'Toca la pantalla para saltar',
                                  ),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF2B2B2B),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
