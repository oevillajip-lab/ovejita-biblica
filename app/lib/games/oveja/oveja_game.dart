import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/content/juegos_datos.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/sound/sonidos.dart';
import '../../core/ui/game_image.dart';
import '../../features/mascot/puppet/sheep_puppet.dart';
import '../comun/game_common.dart';
import '../comun/juntables.dart';

/// La oveja perdida (tipo viborita): la ovejita del jugador, de frente y
/// sonriendo, va juntando a las ovejitas perdidas (Lucas 15). Cada una se
/// suma a la fila como otra cabecita feliz, así la fila crece y va cada vez
/// más rápido. También aparecen espigas (y muy de vez en cuando un talento)
/// oficiales del juego, que se cobran al terminar la parada. No hay que
/// chocar los bordes ni la propia fila (los más chicos no pierden: giran).
class OvejaGame extends StatefulWidget {
  const OvejaGame({
    super.key,
    required this.level,
    required this.onFinish,
    this.characterId = 'ovejita',
    this.alJuntar,
  });

  final int level;
  final GameFinished onFinish;

  /// El personaje del jugador (su cabecita guía la fila).
  final String characterId;

  /// Se juntó una espiga o un talento (la parada lo cobra al terminar).
  final AlJuntar? alJuntar;

  @override
  State<OvejaGame> createState() => _OvejaGameState();
}

class _OvejaGameState extends State<OvejaGame> {
  static const _cols = 8, _rows = 11;
  late final int _goal = const [6, 10, 14, 18][widget.level];
  late final double _seconds = const [60.0, 70.0, 80.0, 80.0][widget.level];
  final _rnd = math.Random();
  final List<(int, int)> _body = [(4, 6), (4, 7), (4, 8)];
  (int, int) _dir = (0, -1);
  (int, int) _next = (0, -1);
  (int, int) _sheep = (2, 3);
  int _found = 0;
  double _elapsed = 0, _acc = 0;
  Timer? _timer;
  bool _over = false;

  /// Espiga o talento en el pasto (uno por vez) y hasta cuándo queda.
  (int, int)? _premio;
  Juntable _premioQue = Juntable.espiga;
  double _premioHasta = 0;
  double _proximoPremio = 4;
  int _espigas = 0;

  /// Gesto de la cabecita que guía (y hasta cuándo).
  MascotMood _gesto = MascotMood.happy;
  double _gestoHasta = 0;

  double get _step => math.max(
    0.11,
    (const [0.42, 0.34, 0.27, 0.22][widget.level]) - _found * 0.012,
  );

  @override
  void initState() {
    super.initState();
    _placeSheep();
    _timer = Timer.periodic(
      const Duration(milliseconds: 40),
      (_) => _tick(0.04),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  (int, int) _libre() {
    (int, int) p;
    do {
      p = (_rnd.nextInt(_cols), _rnd.nextInt(_rows));
    } while (_body.contains(p) || p == _sheep || p == _premio);
    return p;
  }

  void _placeSheep() => _sheep = _libre();

  void _turn((int, int) d) {
    if (d.$1 == -_dir.$1 && d.$2 == -_dir.$2) return;
    _next = d;
  }

  void _gestear(MascotMood m, double segundos) {
    _gesto = m;
    _gestoHasta = _elapsed + segundos;
  }

  void _tick(double dt) {
    if (_over) return;
    _elapsed += dt;
    _acc += dt;
    if (_elapsed >= _seconds) return _end();
    if (_elapsed > _gestoHasta) _gesto = MascotMood.happy;

    // Espigas (y a veces un talento) que aparecen y se van.
    if (_premio == null && _elapsed >= _proximoPremio) {
      _premio = _libre();
      _premioQue = Juntables.sortear(_rnd);
      _premioHasta = _elapsed + 7;
    } else if (_premio != null && _elapsed > _premioHasta) {
      _premio = null;
      _proximoPremio = _elapsed + 2 + _rnd.nextDouble() * 3;
    }

    if (_acc < _step) {
      setState(() {});
      return;
    }
    _acc = 0;
    _dir = _next;
    final head = (_body.first.$1 + _dir.$1, _body.first.$2 + _dir.$2);
    final wall =
        head.$1 < 0 || head.$1 >= _cols || head.$2 < 0 || head.$2 >= _rows;
    if (wall || _body.sublist(0, _body.length - 1).contains(head)) {
      unawaited(Sonidos.instance.tocar('tuf'));
      // Los más chicos no pierden: la ovejita se sorprende y gira.
      if (widget.level == 0) {
        _next = (_dir.$2, -_dir.$1);
        _gestear(MascotMood.surprised, 0.6);
        setState(() {});
        return;
      }
      _gesto = MascotMood.sad;
      return _end();
    }
    _body.insert(0, head);
    if (head == _premio) {
      Juntables.sonar(_premioQue);
      widget.alJuntar?.call(_premioQue);
      if (_premioQue == Juntable.espiga) _espigas++;
      _premio = null;
      _proximoPremio = _elapsed + 3 + _rnd.nextDouble() * 3;
      _gestear(MascotMood.eating, 0.7);
    }
    if (head == _sheep) {
      _found++;
      unawaited(Sonidos.instance.tocar('premio'));
      _gestear(MascotMood.celebrating, 0.8);
      if (_found >= _goal) return _end();
      _placeSheep();
    } else {
      _body.removeLast();
    }
    setState(() {});
  }

  void _end() {
    if (_over) return;
    _over = true;
    _timer?.cancel();
    final r = _found / _goal;
    final stars = r >= 1 ? 3 : (r >= 0.6 ? 2 : (r >= 0.3 ? 1 : 0));
    if (stars >= 2) _gesto = MascotMood.celebrating;
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) widget.onFinish(stars);
    });
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final left = math.max(0, (_seconds - _elapsed).ceil());
    return Column(
      children: [
        GamePrompt(
          Interfaz.f(
            'oveja.oveja_game.junta_ovejitas_perdidas',
            'Junta {1} ovejitas perdidas',
            [_goal],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$_found/$_goal · ${left}s',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (_espigas > 0) ...[
                const SizedBox(width: 8),
                Juntables.icono(Juntable.espiga, 20),
                Text(
                  '$_espigas',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: GestureDetector(
            onPanEnd: (d) {
              final v = d.velocity.pixelsPerSecond;
              if (v.dx.abs() > v.dy.abs()) {
                _turn(v.dx > 0 ? (1, 0) : (-1, 0));
              } else {
                _turn(v.dy > 0 ? (0, 1) : (0, -1));
              }
            },
            child: LayoutBuilder(
              builder: (context, box) {
                final cell = math.min(
                  box.maxWidth / _cols,
                  box.maxHeight / _rows,
                );
                Widget at((int, int) p, Widget child) => Positioned(
                  left: p.$1 * cell,
                  top: p.$2 * cell,
                  width: cell,
                  height: cell,
                  child: child,
                );
                final fondo = JuegosDatos.texto('oveja.fondo');
                return Center(
                  child: Container(
                    width: cell * _cols,
                    height: cell * _rows,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF5D4037),
                        width: 3,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Pasto: el del contenido (juegos.json → oveja.fondo)
                        // o uno dibujado.
                        Positioned.fill(
                          child: fondo == null
                              ? CustomPaint(painter: _Pasto(_cols, _rows))
                              : GameImage(fondo, fit: BoxFit.cover),
                        ),
                        if (_premio case final p?)
                          at(
                            p,
                            Center(child: Juntables.icono(_premioQue, cell)),
                          ),
                        // La perdida espera triste; al juntarla, sonríe.
                        at(
                          _sheep,
                          _Cabecita(
                            characterId: widget.characterId,
                            mood: MascotMood.sad,
                            size: cell,
                          ),
                        ),
                        for (var i = _body.length - 1; i >= 1; i--)
                          at(
                            _body[i],
                            _Cabecita(
                              characterId: widget.characterId,
                              mood: MascotMood.happy,
                              size: cell * 0.9,
                            ),
                          ),
                        at(
                          _body.first,
                          _Cabecita(
                            characterId: widget.characterId,
                            mood: _gesto,
                            size: cell * 1.15,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Row(
            children: [
              for (final (icon, d) in const [
                (Icons.arrow_back_rounded, (-1, 0)),
                (Icons.arrow_upward_rounded, (0, -1)),
                (Icons.arrow_downward_rounded, (0, 1)),
                (Icons.arrow_forward_rounded, (1, 0)),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: BotonServidor(
                      id: 'oveja.oveja_game.boton',
                      child: FilledButton(
                        onPressed: () => _turn(d),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF7CB342),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Icon(icon, size: 30),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// La cabecita del personaje, de frente, con su gesto: el muñeco de la
/// mascota recortado a la cabeza (orejas, lana y cara).
class _Cabecita extends StatelessWidget {
  const _Cabecita({
    required this.characterId,
    required this.mood,
    required this.size,
  });

  final String characterId;
  final MascotMood mood;
  final double size;

  @override
  Widget build(BuildContext context) => OverflowBox(
    maxWidth: size * 2.0,
    maxHeight: size * 2.0,
    child: Align(
      alignment: Alignment.topCenter,
      // La cabeza ocupa poco más de la mitad de arriba del muñeco; la
      // cabecita llena su cuadro (las orejas se asoman a los costados).
      heightFactor: 0.53,
      child: SheepPuppet(
        characterId: characterId,
        mood: mood,
        width: size * 2.0,
        soloCabeza: true,
      ),
    ),
  );
}

/// Pasto en cuadros de dos verdes, con matitas.
class _Pasto extends CustomPainter {
  const _Pasto(this.cols, this.rows);

  final int cols, rows;

  @override
  void paint(Canvas canvas, Size size) {
    final cw = size.width / cols, ch = size.height / rows;
    final claro = Paint()..color = const Color(0xFFA5D66B);
    final oscuro = Paint()..color = const Color(0xFF94CB5A);
    final mata = Paint()
      ..color = const Color(0xFF6FA83C)
      ..strokeWidth = math.max(1.5, cw * 0.05)
      ..strokeCap = StrokeCap.round;
    for (var x = 0; x < cols; x++) {
      for (var y = 0; y < rows; y++) {
        final r = Rect.fromLTWH(x * cw, y * ch, cw + 0.5, ch + 0.5);
        canvas.drawRect(r, (x + y).isEven ? claro : oscuro);
        // Una matita en algunos cuadros, siempre en el mismo lugar.
        if ((x * 7 + y * 3) % 5 == 0) {
          final b = Offset(r.left + cw * 0.3, r.top + ch * 0.75);
          for (final dx in const [-0.08, 0.0, 0.08]) {
            canvas.drawLine(b, b + Offset(dx * cw * 1.5, -ch * 0.22), mata);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Pasto old) => old.cols != cols || old.rows != rows;
}
