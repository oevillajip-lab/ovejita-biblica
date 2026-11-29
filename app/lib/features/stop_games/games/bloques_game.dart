import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'game_common.dart';

/// Bloques del templo (tipo Tetris): acomodar las piedras para completar
/// filas. Cada fila completa cuenta; cada vez caen más rápido. Termina al
/// llegar a la meta, al llenarse el templo o al acabarse el tiempo.
class BloquesGame extends StatefulWidget {
  const BloquesGame({super.key, required this.level, required this.onFinish});

  /// 0: 3 a 6 años · 1: 7 a 11 · 2: jóvenes · 3: adultos.
  final int level;
  final GameFinished onFinish;

  @override
  State<BloquesGame> createState() => _BloquesGameState();
}

const _colors = [
  Color(0xFFE57373),
  Color(0xFFFFB74D),
  Color(0xFFFFD54F),
  Color(0xFF81C784),
  Color(0xFF4FC3F7),
  Color(0xFF7986CB),
  Color(0xFFBA68C8),
];

/// Formas (celdas relativas), una por color.
const _shapes = <List<(int, int)>>[
  [(0, 0), (1, 0), (2, 0), (3, 0)], // I
  [(0, 0), (1, 0), (0, 1), (1, 1)], // O
  [(0, 0), (1, 0), (2, 0), (1, 1)], // T
  [(0, 0), (0, 1), (1, 1), (2, 1)], // J
  [(2, 0), (0, 1), (1, 1), (2, 1)], // L
  [(1, 0), (2, 0), (0, 1), (1, 1)], // S
  [(0, 0), (1, 0), (1, 1), (2, 1)], // Z
];

class _BloquesGameState extends State<BloquesGame> {
  late final int cols = widget.level == 0 ? 8 : 10;
  late final int rows = widget.level == 0 ? 12 : 16;
  late final List<List<int>> _grid = List.generate(
    rows,
    (_) => List.filled(cols, -1),
  );
  late final int _goal = const [3, 6, 10, 14][widget.level];
  late final int _seconds = const [90, 100, 120, 120][widget.level];
  final _rnd = math.Random();
  List<(int, int)> _piece = const [];
  int _color = 0;
  int _px = 0, _py = 0;
  int _lines = 0;
  double _elapsed = 0;
  Timer? _timer;
  bool _over = false;
  double _acc = 0;

  /// Segundos por paso de caída: baja con las filas y con el tiempo.
  double get _step {
    final base = const [0.8, 0.65, 0.5, 0.4][widget.level];
    return math.max(0.12, base - _lines * 0.04 - _elapsed / _seconds * 0.2);
  }

  @override
  void initState() {
    super.initState();
    // Los más chicos no reciben las formas difíciles (S y Z).
    _spawn();
    _timer = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) => _tick(0.05),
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
    if (_over) return;
    _elapsed += dt;
    _acc += dt;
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
    var cleared = 0;
    for (var r = rows - 1; r >= 0; r--) {
      if (_grid[r].every((c) => c >= 0)) {
        _grid.removeAt(r);
        _grid.insert(0, List.filled(cols, -1));
        cleared++;
        r++;
      }
    }
    _lines += cleared;
    if (_lines >= _goal) return _end();
    _spawn();
  }

  void _move(int dx) {
    if (!_over && _fits(_piece, _px + dx, _py)) setState(() => _px += dx);
  }

  void _rotate() {
    if (_over || _color == 1) return;
    final rotated = [for (final (x, y) in _piece) (-y, x)];
    final minX = rotated.map((e) => e.$1).reduce(math.min);
    final minY = rotated.map((e) => e.$2).reduce(math.min);
    final norm = [for (final (x, y) in rotated) (x - minX, y - minY)];
    for (final kick in const [0, -1, 1, -2]) {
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
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) widget.onFinish(stars);
    });
  }

  @override
  Widget build(BuildContext context) {
    final left = math.max(0, _seconds - _elapsed.ceil());
    return Column(
      children: [
        GamePrompt(
          'Completa $_goal filas del templo',
          trailing: Text(
            '$_lines/$_goal · ${left}s',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
        Expanded(
          child: GestureDetector(
            onTap: _rotate,
            onHorizontalDragEnd: (d) =>
                _move((d.primaryVelocity ?? 0) > 0 ? 1 : -1),
            onVerticalDragEnd: (d) {
              if ((d.primaryVelocity ?? 0) > 200) _drop();
            },
            child: LayoutBuilder(
              builder: (context, box) {
                final cell = math.min(
                  box.maxWidth / cols,
                  box.maxHeight / rows,
                );
                return Center(
                  child: Container(
                    width: cell * cols,
                    height: cell * rows,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3E9D2),
                      border: Border.all(
                        color: const Color(0xFF5D4037),
                        width: 3,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: CustomPaint(
                      painter: _GridPainter(
                        grid: _grid,
                        piece: _piece,
                        px: _px,
                        py: _py,
                        color: _color,
                        cell: cell,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
          child: Row(
            children: [
              for (final (icon, fn) in [
                (Icons.arrow_back_rounded, () => _move(-1)),
                (Icons.rotate_right_rounded, _rotate),
                (Icons.arrow_downward_rounded, _drop),
                (Icons.arrow_forward_rounded, () => _move(1)),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FilledButton(
                      onPressed: fn,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF8D6E63),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Icon(icon, size: 30),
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

class _GridPainter extends CustomPainter {
  _GridPainter({
    required this.grid,
    required this.piece,
    required this.px,
    required this.py,
    required this.color,
    required this.cell,
  });

  final List<List<int>> grid;
  final List<(int, int)> piece;
  final int px, py, color;
  final double cell;

  void _block(Canvas c, int x, int y, int k) {
    final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(x * cell + 1, y * cell + 1, cell - 2, cell - 2),
      Radius.circular(cell * 0.18),
    );
    c.drawRRect(r, Paint()..color = _colors[k]);
    c.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFF4E342E),
    );
    // Brillo de piedra tallada.
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          x * cell + cell * 0.2,
          y * cell + cell * 0.15,
          cell * 0.45,
          cell * 0.16,
        ),
        Radius.circular(cell * 0.08),
      ),
      Paint()..color = const Color(0x66FFFFFF),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (var y = 0; y < grid.length; y++) {
      for (var x = 0; x < grid[y].length; x++) {
        if (grid[y][x] >= 0) _block(canvas, x, y, grid[y][x]);
      }
    }
    for (final (cx, cy) in piece) {
      if (py + cy >= 0) _block(canvas, px + cx, py + cy, color);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}
