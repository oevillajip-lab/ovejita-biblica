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
import '../../core/sound/vibrar.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Niños: caen cosas del cielo y la ovejita corre de un lado al otro para
/// atraparlas. Se toca la pantalla y corre hacia ese lado. Lo bueno suma y
/// lo malo resta. Dura un tiempo fijo y cada vez cae todo más rápido. De
/// fondo va el paisaje del mundo, suave (config «fondo_imagen»; la
/// transparencia en juegos.json → atrapar.opacidad_fondo).
class AtraparGame extends StatefulWidget {
  const AtraparGame({
    super.key,
    required this.config,
    required this.easy,
    required this.characterId,
    required this.onFinish,
    this.challenge = false,
    this.alJuntar,
  });

  final Map<String, dynamic> config;
  final bool easy;
  final String characterId;
  final GameFinished onFinish;

  /// Se atrapó una espiga o un talento oficial (la parada lo cobra).
  final AlJuntar? alJuntar;

  /// Desafío final de la zona: más largo y más rápido.
  final bool challenge;

  @override
  State<AtraparGame> createState() => _AtraparGameState();
}

class _Falling {
  _Falling(this.asset, this.good, this.x, this.speed);

  final String asset;
  final bool good;
  final double x; // 0 a 1
  final double speed; // altura de pantalla por segundo
  double y = -0.1;
  bool done = false;
}

/// Un "+1" o "-1" que sube y se desvanece donde se atrapó algo.
/// El dibujo de lo que cae: la espiga y el talento con su dibujo oficial;
/// lo demás, el del contenido.
Widget _dibujo(String asset, double size) =>
    switch (Juntables.deDibujo(asset)) {
      final j? => Center(child: Juntables.icono(j, size)),
      null => GameImage(gameAsset(asset)),
    };

class _Pop {
  _Pop(this.x, this.good);
  final double x;
  final bool good;
  double t = 0;
}

class _AtraparGameState extends State<AtraparGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _rnd = math.Random();
  final List<_Falling> _items = [];
  final List<_Pop> _pops = [];
  late final List<String> _good = (widget.config['buenos'] as List)
      .cast<String>();
  late final List<String> _bad = (widget.config['malos'] as List? ?? const [])
      .cast<String>();
  bool _started = false;

  /// Meta para 3 estrellas.
  /// Juntar esta cantidad termina el juego con 3 estrellas.
  late final int _goal = widget.challenge ? 20 : (widget.easy ? 12 : 15);

  /// Entre 35 y 40 segundos; todo cae cada vez más rápido.
  late final double _duration = widget.challenge ? 40 : 35;

  /// Velocidad de la ovejita (ancho de pantalla por segundo).
  static const _runSpeed = 1.1;

  double _player = 0.5;
  double _target = 0.5;
  bool _facingLeft = false;
  double _runClock = 0;
  int _score = 0;
  int _hits = 0;
  double _elapsed = 0;
  double _spawnIn = 0.6;
  Duration _last = Duration.zero;
  bool _finished = false;
  double _flash = 0;

  @override
  void initState() {
    super.initState();
  }

  void _start() {
    setState(() => _started = true);
    _ticker.start();
  }

  Widget _intro() {
    Widget row(List<String> items, bool good) => Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final a in items.take(4))
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 74,
                height: 74,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: good
                        ? const Color(0xFF43A047)
                        : const Color(0xFFE53935),
                    width: 3,
                  ),
                ),
                child: _dibujo(a, 56),
              ),
              Positioned(
                right: -8,
                top: -8,
                child: CircleAvatar(
                  radius: 15,
                  backgroundColor: good
                      ? const Color(0xFF43A047)
                      : const Color(0xFFE53935),
                  child: Icon(
                    good ? Icons.check_rounded : Icons.close_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xF2FFFFFF),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: const Color(0xFF5D4037), width: 3),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                Interfaz.f('atrapar.atrapar_game.njunta', '{1}\nJunta {2}.', [
                  widget.config['pedido'],
                  _goal,
                ]),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF3E2723),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                Interfaz.t('atrapar.atrapar_game.atrapa_esto', 'Atrapa esto'),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2E7D32),
                ),
              ),
              const SizedBox(height: 8),
              row(_good, true),
              if (_bad.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  Interfaz.t(
                    'atrapar.atrapar_game.esto_no_te_resta_1',
                    'Esto no: te resta 1',
                  ),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFC62828),
                  ),
                ),
                const SizedBox(height: 8),
                row(_bad, false),
              ],
              const SizedBox(height: 18),
              BotonServidor(
                id: 'atrapar.atrapar_game.empezar',
                child: FilledButton.icon(
                  onPressed: _start,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    Interfaz.t('atrapar.atrapar_game.empezar_2', '¡Empezar!'),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF43A047),
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  /// De 0 a 1 a lo largo del juego: todo se acelera.
  double get _pace => (_elapsed / _duration).clamp(0.0, 1.0);

  bool get _running => (_target - _player).abs() > 0.01;

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    if (_finished) return;
    _elapsed += dt;
    _spawnIn -= dt;
    _flash = math.max(0, _flash - dt * 3);

    // La ovejita corre hacia donde se tocó.
    final diff = _target - _player;
    if (diff.abs() > 0.01) {
      final step = _runSpeed * dt * diff.sign;
      _player = step.abs() >= diff.abs() ? _target : _player + step;
      _facingLeft = diff < 0;
      _runClock += dt;
    }

    if (_spawnIn <= 0) {
      final bad = _bad.isNotEmpty && _rnd.nextDouble() < 0.22 + 0.12 * _pace;
      final list = bad ? _bad : _good;
      // Arranca ágil y termina el doble de rápido (con tope).
      final base = widget.easy ? 0.28 : 0.34;
      final speed = math.min(
        1.1,
        base * (1 + 1.4 * _pace) + _rnd.nextDouble() * 0.08,
      );
      _items.add(
        _Falling(
          list[_rnd.nextInt(list.length)],
          !bad,
          0.1 + _rnd.nextDouble() * 0.8,
          speed,
        ),
      );
      final gap = (widget.easy ? 0.85 : 0.7) * (1 - 0.55 * _pace);
      _spawnIn = gap + _rnd.nextDouble() * 0.2;
    }
    for (final it in _items) {
      it.y += it.speed * dt;
      // La ovejita ocupa abajo, entre 0.74 y 0.92 de alto.
      if (!it.done &&
          it.y > 0.72 &&
          it.y < 0.92 &&
          (it.x - _player).abs() < 0.15) {
        it.done = true;
        _pops.add(_Pop(it.x, it.good));
        if (it.good) {
          _score++;
          final j = Juntables.deDibujo(it.asset);
          if (j != null) {
            Juntables.sonar(j);
            widget.alJuntar?.call(j);
          } else {
            unawaited(Sonidos.instance.tocar('premio'));
          }
        } else {
          unawaited(Sonidos.instance.tocar('tuf'));
          Vibrar.suave();
          _score = math.max(0, _score - 1);
          _hits++;
          _flash = 1;
        }
      }
    }
    for (final p in _pops) {
      p.t += dt;
    }
    _pops.removeWhere((p) => p.t > 0.8);
    _items.removeWhere((it) => it.done || it.y > 1.1);
    if (_elapsed >= _duration || _score >= _goal) _finish();
    setState(() {});
  }

  void _finish() {
    _finished = true;
    _ticker.stop();
    final ratio = _score / _goal;
    final stars = ratio >= 1 && _hits <= 3
        ? 3
        : (ratio >= 0.6 ? 2 : (ratio >= 0.25 ? 1 : 0));
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) widget.onFinish(stars);
    });
  }

  Color get _bg {
    final hex = (widget.config['fondo'] as String? ?? '#BFE6F7').replaceAll(
      '#',
      '',
    );
    return Color(int.parse('FF$hex', radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    if (!_started) return _intro();
    final left = math.max(0, (_duration - _elapsed).ceil());
    return Column(
      children: [
        GamePrompt(
          widget.config['pedido'] as String,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 30, height: 30, child: _dibujo(_good.first, 28)),
              const SizedBox(width: 4),
              Text(
                '$_score/$_goal',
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
              final w = box.maxWidth;
              final h = box.maxHeight;
              final item = math.min(w * 0.24, h * 0.15);
              final sheep = w * 0.34;
              void aim(Offset p) => _target = (p.dx / w).clamp(0.1, 0.9);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => aim(d.localPosition),
                onPanDown: (d) => aim(d.localPosition),
                onPanUpdate: (d) => aim(d.localPosition),
                child: Container(
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  decoration: BoxDecoration(
                    color: Color.lerp(
                      _bg,
                      const Color(0xFFFF8A80),
                      _flash * 0.5,
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      if (widget.config['fondo_imagen'] case final String f)
                        Positioned.fill(
                          child: Opacity(
                            opacity: JuegosDatos.numero(
                              'atrapar.opacidad_fondo',
                              0.35,
                            ).clamp(0.0, 1.0),
                            child: GameImage(f, fit: BoxFit.cover),
                          ),
                        ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: h * 0.08,
                        child: const ColoredBox(color: Color(0xFF8DC85A)),
                      ),
                      for (final it in _items)
                        Positioned(
                          left: it.x * (w - 24) - item / 2,
                          top: it.y * h - item / 2,
                          width: item,
                          height: item,
                          child: _dibujo(it.asset, item * 0.8),
                        ),
                      for (final p in _pops)
                        Positioned(
                          left: p.x * (w - 24) - 30,
                          top: h * (0.66 - p.t * 0.12),
                          width: 60,
                          child: Opacity(
                            opacity: (1 - p.t / 0.8).clamp(0.0, 1.0),
                            child: Text(
                              p.good ? '+1' : '-1',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                                color: p.good
                                    ? const Color(0xFF2E7D32)
                                    : const Color(0xFFC62828),
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        left: _player * (w - 24) - sheep / 2,
                        // Parada sobre el pasto de abajo, no flotando.
                        top: (h - 12) - h * 0.08 - sheep * 0.6,
                        width: sheep,
                        height: sheep * 0.7,
                        child: SideSheep(
                          characterId: widget.characterId,
                          t: _runClock,
                          pose: _running ? SidePose.run : SidePose.idle,
                          faceRight: !_facingLeft,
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
