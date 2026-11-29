import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'game_common.dart';

/// La honda de David (tipo Arkanoid): mover la honda para que la piedrita
/// rebote y rompa los ladrillos. 3 corazones. La piedra va cada vez más
/// rápido. Termina al romper todo, sin corazones o al acabarse el tiempo.
class HondaGame extends StatefulWidget {
  const HondaGame({super.key, required this.level, required this.onFinish});

  final int level;
  final GameFinished onFinish;

  @override
  State<HondaGame> createState() => _HondaGameState();
}

class _Brick {
  _Brick(this.rect, this.color, this.hits);
  final Rect rect;
  final Color color;
  int hits;
}

const _brickColors = [
  Color(0xFFE57373),
  Color(0xFFFFB74D),
  Color(0xFFFFD54F),
  Color(0xFF81C784),
  Color(0xFF4FC3F7),
  Color(0xFFBA68C8),
];

class _HondaGameState extends State<HondaGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  late final int _rows = const [2, 3, 4, 5][widget.level];
  late final double _seconds = const [60.0, 75.0, 90.0, 90.0][widget.level];
  late final double _paddleW = const [0.34, 0.28, 0.22, 0.2][widget.level];
  final List<_Brick> _bricks = [];
  int _total = 0;
  double _paddle = 0.5;
  Offset _ball = const Offset(0.5, 0.8);
  Offset _vel = const Offset(0.25, -0.5);
  bool _launched = false;
  int _lives = 3;
  double _elapsed = 0;
  Duration _last = Duration.zero;
  bool _over = false;

  @override
  void initState() {
    super.initState();
    const cols = 6;
    for (var r = 0; r < _rows; r++) {
      for (var c = 0; c < cols; c++) {
        _bricks.add(
          _Brick(
            Rect.fromLTWH(0.02 + c * 0.16, 0.08 + r * 0.06, 0.15, 0.05),
            _brickColors[(r + c) % _brickColors.length],
            widget.level >= 2 && r == 0 ? 2 : 1,
          ),
        );
      }
    }
    _total = _bricks.length;
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  double get _speed {
    final base = const [0.45, 0.55, 0.65, 0.75][widget.level];
    return base * (1 + 0.6 * (_elapsed / _seconds).clamp(0.0, 1.0));
  }

  void _tick(Duration now) {
    final dt = math.min(0.03, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_over) return;
    _elapsed += dt;
    if (_elapsed >= _seconds) return _end();
    if (!_launched) {
      _ball = Offset(_paddle, 0.86);
      setState(() {});
      return;
    }
    final v = _vel / _vel.distance * _speed;
    var b = _ball + v * dt;
    var nv = v;
    const r = 0.018;
    if (b.dx < r || b.dx > 1 - r) nv = Offset(-nv.dx, nv.dy);
    if (b.dy < r) nv = Offset(nv.dx, nv.dy.abs());
    // Honda.
    if (nv.dy > 0 &&
        b.dy > 0.875 &&
        b.dy < 0.91 &&
        (b.dx - _paddle).abs() < _paddleW / 2 + r) {
      final hit = (b.dx - _paddle) / (_paddleW / 2);
      nv = Offset(hit * 0.8, -1);
    }
    for (final br in _bricks) {
      if (br.hits <= 0) continue;
      if (br.rect.inflate(r).contains(b)) {
        br.hits--;
        final fromSide = b.dx < br.rect.left || b.dx > br.rect.right;
        nv = fromSide ? Offset(-nv.dx, nv.dy) : Offset(nv.dx, -nv.dy);
        break;
      }
    }
    _bricks.removeWhere((x) => x.hits <= 0);
    if (_bricks.isEmpty) return _end();
    if (b.dy > 1.02) {
      _lives--;
      _launched = false;
      if (_lives <= 0) return _end();
      b = Offset(_paddle, 0.86);
      nv = const Offset(0.25, -0.5);
    }
    setState(() {
      _ball = b;
      _vel = nv;
    });
  }

  void _end() {
    if (_over) return;
    _over = true;
    _ticker.stop();
    final r = (_total - _bricks.length) / _total;
    final stars = r >= 1 ? 3 : (r >= 0.6 ? 2 : (r >= 0.3 ? 1 : 0));
    Future.delayed(const Duration(milliseconds: 600), () {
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
          _launched ? '¡Rompe los ladrillos!' : 'Toca para lanzar la piedrita',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                Icon(
                  i < _lives
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: const Color(0xFFE53935),
                ),
              const SizedBox(width: 6),
              Text(
                '${left}s',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth, h = box.maxHeight;
              return GestureDetector(
                onTap: () => setState(() => _launched = true),
                onPanUpdate: (d) => setState(
                  () => _paddle = (d.localPosition.dx / w).clamp(
                    _paddleW / 2,
                    1 - _paddleW / 2,
                  ),
                ),
                onPanStart: (_) => _launched = true,
                child: Container(
                  margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFBFE6F7), Color(0xFFE8F5C8)],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFF5D4037),
                      width: 3,
                    ),
                  ),
                  child: CustomPaint(
                    size: Size(w, h),
                    painter: _HondaPainter(
                      bricks: _bricks,
                      ball: _ball,
                      paddle: _paddle,
                      paddleW: _paddleW,
                    ),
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

class _HondaPainter extends CustomPainter {
  _HondaPainter({
    required this.bricks,
    required this.ball,
    required this.paddle,
    required this.paddleW,
  });

  final List<_Brick> bricks;
  final Offset ball;
  final double paddle, paddleW;

  @override
  void paint(Canvas c, Size s) {
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = const Color(0xFF4E342E);
    for (final b in bricks) {
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          b.rect.left * s.width,
          b.rect.top * s.height,
          b.rect.width * s.width,
          b.rect.height * s.height,
        ),
        const Radius.circular(6),
      );
      c.drawRRect(
        r,
        Paint()..color = b.hits > 1 ? const Color(0xFFBCAAA4) : b.color,
      );
      c.drawRRect(r, outline);
    }
    // Honda de cuero.
    final pr = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(paddle * s.width, 0.9 * s.height),
        width: paddleW * s.width,
        height: 16,
      ),
      const Radius.circular(8),
    );
    c.drawRRect(pr, Paint()..color = const Color(0xFF8D6E63));
    c.drawRRect(pr, outline);
    // Piedrita.
    final bp = Offset(ball.dx * s.width, ball.dy * s.height);
    c.drawCircle(bp, 10, Paint()..color = const Color(0xFF9E9E9E));
    c.drawCircle(bp, 10, outline);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}
