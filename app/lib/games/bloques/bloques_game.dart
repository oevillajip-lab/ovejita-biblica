import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../comun/game_common.dart';
import '../comun/game_kit.dart';
import '../../core/resources/recursos.dart';
import '../../core/sound/sonidos.dart';
import '../../core/sound/vibrar.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Bloques del templo (tipo Tetris): Nehemías reconstruye el muro de
/// Jerusalén (Nehemías 2–6). Todo táctil: arrastra para mover, desliza hacia
/// abajo para soltar y toca (o el botón) para girar. Cada fila completa sube
/// el muro. Niveles sin fin: más rápido y con más filas por completar.
class BloquesGame extends StatefulWidget {
  const BloquesGame({
    super.key,
    required this.level,
    required this.onFinish,
    this.startLevel = 1,
    this.onRun,
    this.showIntro = false,
    this.semilla,
    this.onDesafio,
    this.maxSegundos = 900,
  });

  /// 0: 3 a 6 años · 1: 7 a 11 · 2: jóvenes · 3: adultos.
  final int level;
  final GameFinished onFinish;
  final int startLevel;
  final RunFinished? onRun;
  final bool showIntro;

  /// Desafío: las mismas piezas para los dos jugadores.
  final int? semilla;

  /// Desafío: gana quien aguanta más (sin meta ni minuto); al perder se
  /// manda la marca (tiempo y líneas).
  final DesafioTerminado? onDesafio;

  /// Tope de tiempo en un desafío.
  final int maxSegundos;

  @override
  State<BloquesGame> createState() => _BloquesGameState();
}

/// Piedra de cada forma: imagen y tinte.
const _looks = <(String, Color?)>[
  ('lab-pared', null),
  ('plat-piedra', null),
  ('lab-jeroglifico', null),
  ('lab-pared', Color(0xFFB0BEC5)),
  ('lab-piso2', null),
  ('lab-pared', Color(0xFFFFCC80)),
  ('plat-piedra', Color(0xFFD7CCC8)),
];

const _shapes = <List<(int, int)>>[
  [(0, 0), (1, 0), (2, 0), (3, 0)],
  [(0, 0), (1, 0), (0, 1), (1, 1)],
  [(0, 0), (1, 0), (2, 0), (1, 1)],
  [(0, 0), (0, 1), (1, 1), (2, 1)],
  [(2, 0), (0, 1), (1, 1), (2, 1)],
  [(1, 0), (2, 0), (0, 1), (1, 1)],
  [(0, 0), (1, 0), (1, 1), (2, 1)],
];

class _BloquesGameState extends State<BloquesGame> {
  // Más chicas para los mayores (de 12 años en adelante): más lugar y la
  // partida dura más.
  late final int cols = const [8, 10, 12, 12][widget.level.clamp(0, 3)];
  late final int rows = const [13, 16, 22, 22][widget.level.clamp(0, 3)];
  late final List<List<int>> _grid = List.generate(
    rows,
    (_) => List.filled(cols, -1),
  );
  late final int _lvl = widget.startLevel;
  // Partida de 1 minuto: desde el segundo 20 las piezas caen cada vez más
  // rápido.
  late final int _goal = math.min(10, 2 + _lvl ~/ 2 + widget.level);
  bool get _desafio => widget.onDesafio != null;
  int get _seconds => _desafio ? widget.maxSegundos : 60;
  late final _rnd = math.Random(widget.semilla);
  List<(int, int)> _piece = const [];
  int _color = 0, _px = 0, _py = 0, _lines = 0;

  /// Piezas que se apoyaron (dato del desafío).
  int _piezas = 0;
  double _elapsed = 0, _acc = 0;
  Timer? _timer;
  bool _over = false;
  late bool _intro = widget.showIntro;
  double _dragAcc = 0;
  double _cell = 20;
  int _flashRows = 0;

  double get _step {
    final base = 0.75 / difficulty(widget.level, _lvl);
    final rush = math.max(0.0, _elapsed - 20) * 0.014;
    return math.max(0.08, base - _lines * 0.012 - rush);
  }

  @override
  void initState() {
    super.initState();
    if (!_intro) _begin();
  }

  void _begin() {
    _intro = false;
    _spawn();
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

  void _spawn() {
    final n = widget.level == 0 ? 5 : 7;
    _color = _rnd.nextInt(n);
    _piece = _shapes[_color];
    _px = cols ~/ 2 - 1;
    _py = 0;
    if (!_fits(_piece, _px, _py)) _end();
  }

  bool _fits(List<(int, int)> p, int x, int y) {
    for (final (cx, cy) in p) {
      final gx = x + cx, gy = y + cy;
      if (gx < 0 || gx >= cols || gy >= rows) return false;
      if (gy >= 0 && _grid[gy][gx] >= 0) return false;
    }
    return true;
  }

  void _tick(double dt) {
    if (_over || _intro) return;
    _elapsed += dt;
    _acc += dt;
    if (_flashRows > 0) _flashRows--;
    if (_elapsed >= _seconds) return _end();
    if (_acc >= _step) {
      _acc = 0;
      _down();
    }
    setState(() {});
  }

  void _down() {
    if (_fits(_piece, _px, _py + 1)) {
      _py++;
      return;
    }
    for (final (cx, cy) in _piece) {
      if (_py + cy >= 0) _grid[_py + cy][_px + cx] = _color;
    }
    _piezas++;
    // La pieza se apoya: «tuf» y un toque suave.
    unawaited(Sonidos.instance.tocar('tuf'));
    Vibrar.suave();
    var cleared = 0;
    for (var r = rows - 1; r >= 0; r--) {
      if (_grid[r].every((c) => c >= 0)) {
        _grid.removeAt(r);
        _grid.insert(0, List.filled(cols, -1));
        cleared++;
        r++;
      }
    }
    if (cleared > 0) _flashRows = 8;
    _lines += cleared;
    if (!_desafio && _lines >= _goal) return _end();
    _spawn();
  }

  void _move(int dx) {
    if (!_over && _fits(_piece, _px + dx, _py)) setState(() => _px += dx);
  }

  void _rotate() {
    if (_over || _color == 1) return;
    final rot = [for (final (x, y) in _piece) (-y, x)];
    final minX = rot.map((e) => e.$1).reduce(math.min);
    final minY = rot.map((e) => e.$2).reduce(math.min);
    final norm = [for (final (x, y) in rot) (x - minX, y - minY)];
    for (final kick in const [0, -1, 1, -2, 2]) {
      if (_fits(norm, _px + kick, _py)) {
        setState(() {
          _piece = norm;
          _px += kick;
        });
        return;
      }
    }
  }

  void _drop() {
    if (_over) return;
    while (_fits(_piece, _px, _py + 1)) {
      _py++;
    }
    _down();
    setState(() {});
  }

  void _end() {
    if (_over) return;
    _over = true;
    _timer?.cancel();
    final r = _lines / _goal;
    final stars = r >= 1 ? 3 : (r >= 0.6 ? 2 : (r >= 0.25 ? 1 : 0));
    setState(() {});
    final marca = MarcaDesafio(
      ms: (_elapsed * 1000).round(),
      extra: _lines,
      datos: {'piezas': _piezas},
    );
    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      final desafio = widget.onDesafio;
      if (desafio != null) {
        desafio(marca);
      } else if (widget.onRun != null) {
        widget.onRun!(
          stars,
          level: r >= 1 ? _lvl + 1 : _lvl,
          espigas: _lines,
          talentos: r >= 1 ? 1 : 0,
          datos: {'piezas': _piezas},
        );
      } else {
        widget.onFinish(stars);
      }
    });
  }

  Widget _block(int k, {double opacity = 1}) {
    final (img, tint) = _looks[k % _looks.length];
    Widget w = spr(img, fit: BoxFit.fill);
    if (tint != null) {
      w = ColorFiltered(
        colorFilter: ColorFilter.mode(tint, BlendMode.modulate),
        child: w,
      );
    }
    return Opacity(opacity: opacity, child: w);
  }

  @override
  Widget build(BuildContext context) {
    if (_intro) {
      return GameIntro(
        title: Interfaz.t(
          'bloques.bloques_game.el_muro_de_nehemias',
          'El muro de Nehemías',
        ),
        reference: Interfaz.t(
          'bloques.bloques_game.nehemias_2_17_18_6_15',
          'Nehemías 2:17-18; 6:15',
        ),
        story: Interfaz.t(
          'bloques.bloques_game.los_muros_de_jerusalen_estaban_caidos',
          'Los muros de Jerusalén estaban caídos. Nehemías oró y animó a todos: «¡Levantémonos y edifiquemos!». Trabajando juntos, terminaron el muro en 52 días. ¡Acomoda las piedras!',
        ),
        background: '$mundo/fondo-muro.jpg',
        level: _lvl,
        tips: [
          (
            Icons.swipe_rounded,
            Interfaz.t(
              'bloques.bloques_game.arrastra_el_dedo_a_los_costados',
              'Arrastra el dedo a los costados para mover la piedra.',
            ),
          ),
          (
            Icons.touch_app_rounded,
            Interfaz.t(
              'bloques.bloques_game.toca_la_pantalla_o_el_boton',
              'Toca la pantalla o el botón para girarla.',
            ),
          ),
          (
            Icons.south_rounded,
            Interfaz.t(
              'bloques.bloques_game.desliza_rapido_hacia_abajo_para_soltarla',
              'Desliza rápido hacia abajo para soltarla.',
            ),
          ),
          (
            Icons.view_week_rounded,
            Interfaz.t(
              'bloques.bloques_game.completa_filas_para_levantar_el_muro',
              'Completa filas para levantar el muro.',
            ),
          ),
        ],
        onStart: () => setState(_begin),
      );
    }
    // Sombra de dónde cae la pieza.
    var ghost = _py;
    while (_fits(_piece, _px, ghost + 1)) {
      ghost++;
    }
    final left = math.max(0, _seconds - _elapsed.ceil());
    return Stack(
      children: [
        Positioned.fill(
          child: Image(
            image: Recursos.instance.imagen('$mundo/fondo-muro.jpg'),
            fit: BoxFit.cover,
          ),
        ),
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: Row(
                children: [
                  if (_desafio)
                    HudChip(icon: spr('lab-pared'), text: '$_lines', width: 90)
                  else
                    _Meta(hechas: _lines, meta: _goal),
                  const Spacer(),
                  if (!_desafio) ...[
                    HudChip(
                      icon: const Icon(Icons.flag_rounded, size: 20),
                      text: '$_lvl',
                      width: 64,
                    ),
                    const SizedBox(width: 6),
                  ],
                  // En un desafío se ve cuánto lleva aguantando.
                  HudChip(
                    icon: const Icon(Icons.timer_rounded, size: 20),
                    text: relojTexto(_desafio ? _elapsed : left.toDouble()),
                    width: 84,
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  _cell = math
                      .min(box.maxWidth / cols, box.maxHeight / rows)
                      .floorToDouble();
                  final cell = _cell;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _rotate,
                    onHorizontalDragStart: (_) => _dragAcc = 0,
                    onHorizontalDragUpdate: (d) {
                      _dragAcc += d.delta.dx;
                      while (_dragAcc > cell * 0.8) {
                        _move(1);
                        _dragAcc -= cell * 0.8;
                      }
                      while (_dragAcc < -cell * 0.8) {
                        _move(-1);
                        _dragAcc += cell * 0.8;
                      }
                    },
                    onVerticalDragEnd: (d) {
                      if ((d.primaryVelocity ?? 0) > 300) _drop();
                    },
                    child: Center(
                      child: Container(
                        width: cell * cols + 6,
                        height: cell * rows + 6,
                        decoration: BoxDecoration(
                          color: const Color(0x55FFF3E0),
                          border: Border.all(
                            color: const Color(0xFF5D4037),
                            width: 3,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Stack(
                          children: [
                            for (var y = 0; y < rows; y++)
                              for (var x = 0; x < cols; x++)
                                if (_grid[y][x] >= 0)
                                  Positioned(
                                    left: x * cell,
                                    top: y * cell,
                                    width: cell,
                                    height: cell,
                                    child: _block(_grid[y][x]),
                                  ),
                            for (final (cx, cy) in _piece)
                              if (ghost + cy >= 0)
                                Positioned(
                                  left: (_px + cx) * cell,
                                  top: (ghost + cy) * cell,
                                  width: cell,
                                  height: cell,
                                  child: _block(_color, opacity: 0.25),
                                ),
                            for (final (cx, cy) in _piece)
                              if (_py + cy >= 0)
                                Positioned(
                                  left: (_px + cx) * cell,
                                  top: (_py + cy) * cell,
                                  width: cell,
                                  height: cell,
                                  child: _block(_color),
                                ),
                            if (_flashRows > 0)
                              Positioned.fill(
                                child: ColoredBox(
                                  color: Colors.white.withValues(
                                    alpha: _flashRows / 16,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: BotonServidor(
                  id: 'bloques.bloques_game.girar',
                  child: FilledButton.icon(
                    onPressed: _rotate,
                    icon: const Icon(Icons.rotate_right_rounded, size: 30),
                    label: Text(
                      Interfaz.t('bloques.bloques_game.girar_2', 'Girar'),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF8D6E63),
                      foregroundColor: Colors.white,
                      textStyle: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_over)
          GameBanner(
            _desafio
                ? Interfaz.f(
                    'bloques.bloques_game.aguantaste',
                    '¡Aguantaste {1}!',
                    [relojTexto(_elapsed)],
                  )
                : (_lines >= _goal
                      ? Interfaz.t(
                          'bloques.bloques_game.el_muro_esta_mas_alto',
                          '¡El muro está más alto!',
                        )
                      : Interfaz.t(
                          'bloques.bloques_game.buen_trabajo_constructor',
                          '¡Buen trabajo, constructor!',
                        )),
          ),
      ],
    );
  }
}

/// «Meta: 3/5 filas» con una barrita que se llena.
class _Meta extends StatelessWidget {
  const _Meta({required this.hechas, required this.meta});

  final int hechas;
  final int meta;

  @override
  Widget build(BuildContext context) => Container(
    width: 132,
    padding: const EdgeInsets.fromLTRB(10, 5, 10, 7),
    decoration: BoxDecoration(
      color: const Color(0xEEFFFBF0),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF5D4037), width: 2),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            Interfaz.f(
              'bloques.bloques_game.meta_filas',
              'Meta: {1}/{2} filas',
              [math.min(hechas, meta), meta],
            ),
            maxLines: 1,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: Color(0xFF3E2723),
            ),
          ),
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: meta == 0 ? 0 : (hechas / meta).clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: const Color(0xFFE6DCCB),
            color: const Color(0xFF43A047),
          ),
        ),
      ],
    ),
  );
}
