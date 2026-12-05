import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../comun/game_common.dart';
import '../../core/resources/recursos.dart';
import '../../core/errores/errores.dart';
import '../../core/interfaz/interfaz.dart';

/// Rompecabezas: la imagen está cortada en piezas mezcladas. Se toca una
/// pieza y después otra para cambiarlas de lugar. Las que quedan en su lugar
/// se marcan en verde. Tiene reloj.
class RompecabezasGame extends StatefulWidget {
  RompecabezasGame({
    super.key,
    required this.image,
    required this.side,
    required this.seconds,
    required this.onFinish,
    this.source = const Rect.fromLTWH(0, 0, 1, 1),
    String? prompt,
  }) : prompt =
           prompt ??
           Interfaz.t(
             'rompecabezas.rompecabezas_game.arma_el_rompecabezas',
             'Arma el rompecabezas',
           );

  /// Imagen de la app (assets/...).
  final String image;

  /// Piezas por lado (2 = 4 piezas, 3 = 9, 4 = 16).
  final int side;
  final int seconds;
  final GameFinished onFinish;

  /// Parte de la imagen que se usa, en fracciones (0 a 1). Se ajusta para
  /// que sea cuadrada.
  final Rect source;
  final String prompt;

  @override
  State<RompecabezasGame> createState() => _RompecabezasGameState();
}

class _RompecabezasGameState extends State<RompecabezasGame> {
  ui.Image? _img;
  late List<int> _order; // _order[lugar] = pieza
  int? _selected;
  int _swaps = 0;
  bool _over = false;
  bool _peek = false;

  int get _n => widget.side * widget.side;

  @override
  void initState() {
    super.initState();
    _order = List.generate(_n, (i) => i);
    final rnd = math.Random();
    do {
      _order.shuffle(rnd);
    } while (_correctCount() > _n ~/ 3);
    _load();
  }

  Future<void> _load() async {
    final provider = Recursos.instance.imagen(widget.image);
    final stream = provider.resolve(ImageConfiguration.empty);
    final done = Completer<ui.Image>();
    late ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        if (!done.isCompleted) done.complete(info.image);
        stream.removeListener(listener);
      },
      onError: (e, _) {
        if (!done.isCompleted) done.completeError(e);
        stream.removeListener(listener);
      },
    );
    stream.addListener(listener);
    try {
      final img = await done.future;
      if (mounted) setState(() => _img = img);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'rompecabezas_game.load');
      if (mounted) widget.onFinish(1);
    }
  }

  int _correctCount() {
    var c = 0;
    for (var i = 0; i < _order.length; i++) {
      if (_order[i] == i) c++;
    }
    return c;
  }

  void _tap(int place) {
    if (_over) return;
    if (_order[place] == place) return; // ya está en su lugar
    final s = _selected;
    if (s == null) {
      setState(() => _selected = place);
      return;
    }
    if (s == place) {
      setState(() => _selected = null);
      return;
    }
    setState(() {
      final t = _order[s];
      _order[s] = _order[place];
      _order[place] = t;
      _selected = null;
      _swaps++;
    });
    if (_correctCount() == _n) _end(done: true);
  }

  void _end({required bool done}) {
    if (_over) return;
    _over = true;
    setState(() {});
    int stars;
    if (done) {
      // Lo mínimo es una pieza menos que el total.
      final extra = _swaps - (_n - 1);
      stars = extra <= _n ~/ 3 ? 3 : 2;
    } else {
      final ratio = _correctCount() / _n;
      stars = ratio >= 0.75 ? 2 : (ratio >= 0.4 ? 1 : 0);
    }
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) widget.onFinish(stars);
    });
  }

  /// Parte cuadrada de la imagen en píxeles.
  Rect _sourceRect(ui.Image img) {
    final w = img.width.toDouble(), h = img.height.toDouble();
    final r = widget.source;
    var side = math.min(r.width * w, r.height * h);
    side = math.min(side, math.min(w, h));
    final cx = (r.center.dx * w).clamp(side / 2, w - side / 2);
    final cy = (r.center.dy * h).clamp(side / 2, h - side / 2);
    return Rect.fromCenter(center: Offset(cx, cy), width: side, height: side);
  }

  @override
  Widget build(BuildContext context) {
    final img = _img;
    final playful = AppStyleData.of(context).isPlayful;
    return Column(
      children: [
        GamePrompt(
          widget.prompt,
          trailing: Text(
            '${_correctCount()}/$_n',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Color(0xFF2E7D32),
            ),
          ),
        ),
        GameClock(
          seconds: widget.seconds,
          running: !_over && img != null,
          onEnd: () => _end(done: false),
        ),
        Expanded(
          child: img == null
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(
                  builder: (context, box) {
                    final size = math.min(
                      box.maxWidth - 32,
                      box.maxHeight - 70,
                    );
                    final cell = size / widget.side;
                    final src = _sourceRect(img);
                    final piece = src.width / widget.side;
                    return Column(
                      children: [
                        Container(
                          width: size + 8,
                          height: size + 8,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: playful
                                  ? PlayfulColors.outline
                                  : AppColors.goldSoft,
                              width: playful ? 3 : 1.5,
                            ),
                          ),
                          child: _peek
                              ? CustomPaint(painter: _PiecePainter(img, src))
                              : Stack(
                                  children: [
                                    for (var place = 0; place < _n; place++)
                                      Positioned(
                                        left: (place % widget.side) * cell,
                                        top: (place ~/ widget.side) * cell,
                                        width: cell,
                                        height: cell,
                                        child: GestureDetector(
                                          onTap: () => _tap(place),
                                          child: _Piece(
                                            image: img,
                                            src: Rect.fromLTWH(
                                              src.left +
                                                  (_order[place] %
                                                          widget.side) *
                                                      piece,
                                              src.top +
                                                  (_order[place] ~/
                                                          widget.side) *
                                                      piece,
                                              piece,
                                              piece,
                                            ),
                                            selected: _selected == place,
                                            correct: _order[place] == place,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                        ),
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTapDown: (_) => setState(() => _peek = true),
                          onTapUp: (_) => setState(() => _peek = false),
                          onTapCancel: () => setState(() => _peek = false),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.visibility_rounded,
                                  color: AppColors.textPrimary,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  Interfaz.t(
                                    'rompecabezas.rompecabezas_game.manten_para_ver_la_imagen',
                                    'Mantén para ver la imagen',
                                  ),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _Piece extends StatelessWidget {
  const _Piece({
    required this.image,
    required this.src,
    required this.selected,
    required this.correct,
  });

  final ui.Image image;
  final Rect src;
  final bool selected;
  final bool correct;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: EdgeInsets.all(selected ? 4 : 1),
      decoration: BoxDecoration(
        border: Border.all(
          color: selected
              ? const Color(0xFFFFB300)
              : (correct ? const Color(0xFF43A047) : Colors.white),
          width: selected ? 4 : 2,
        ),
        borderRadius: BorderRadius.circular(6),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: CustomPaint(painter: _PiecePainter(image, src)),
      ),
    );
  }
}

class _PiecePainter extends CustomPainter {
  _PiecePainter(this.image, this.src);

  final ui.Image image;
  final Rect src;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImageRect(
      image,
      src,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_PiecePainter old) => old.src != src || old.image != image;
}
