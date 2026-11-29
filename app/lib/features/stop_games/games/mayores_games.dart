import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_style.dart';
import '../../../core/ui/app_button.dart';
import '../../adventure/adventure_map.dart';
import 'game_common.dart';

/// Jóvenes y adultos: 3 preguntas sobre la zona.
class TriviaStopGame extends StatefulWidget {
  const TriviaStopGame({
    super.key,
    required this.questions,
    required this.onFinish,
  });

  final List<ZoneQuestion> questions;
  final GameFinished onFinish;

  @override
  State<TriviaStopGame> createState() => _TriviaStopGameState();
}

class _TriviaStopGameState extends State<TriviaStopGame> {
  late final List<ZoneQuestion> _qs = (widget.questions.toList()..shuffle())
      .take(3)
      .toList();
  int _i = 0;
  int? _chosen;
  int _right = 0;

  void _choose(int k) {
    if (_chosen != null) return;
    setState(() {
      _chosen = k;
      if (k == _qs[_i].correct) _right++;
    });
  }

  void _next() {
    if (_i + 1 >= _qs.length) {
      widget.onFinish(math.max(1, _right));
    } else {
      setState(() {
        _i++;
        _chosen = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _qs[_i];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        GamePrompt('Pregunta ${_i + 1} de ${_qs.length}'),
        _Card(
          child: Text(
            q.question,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (var k = 0; k < q.options.length; k++) ...[
          _Choice(
            text: q.options[k],
            state: _chosen == null
                ? 0
                : k == q.correct
                ? 1
                : (k == _chosen ? 2 : 3),
            onTap: () => _choose(k),
          ),
          const SizedBox(height: 10),
        ],
        if (_chosen != null) ...[
          Text(
            q.reference,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontStyle: FontStyle.italic,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          AppButton(
            label: _i + 1 >= _qs.length ? 'Terminar' : 'Siguiente',
            color: PlayfulColors.green,
            onPressed: _next,
          ),
        ],
      ],
    );
  }
}

/// Jóvenes y adultos: unir con flecha. Se toca un elemento de la izquierda y
/// después su pareja de la derecha.
class UnirGame extends StatefulWidget {
  const UnirGame({super.key, required this.pairs, required this.onFinish});

  final List<(String, String)> pairs;
  final GameFinished onFinish;

  @override
  State<UnirGame> createState() => _UnirGameState();
}

class _UnirGameState extends State<UnirGame> {
  late final List<(String, String)> _pairs = (widget.pairs.toList()..shuffle())
      .take(4)
      .toList();
  late final List<String> _right = _pairs.map((p) => p.$2).toList()..shuffle();
  final Map<int, String> _matched = {};
  int? _selected;
  String? _wrong;
  int _mistakes = 0;
  final _leftKeys = List.generate(4, (_) => GlobalKey());
  final _rightKeys = List.generate(4, (_) => GlobalKey());
  final _stackKey = GlobalKey();

  void _pickRight(String r) {
    final s = _selected;
    if (s == null || _matched.containsValue(r)) return;
    if (_pairs[s].$2 == r) {
      setState(() {
        _matched[s] = r;
        _selected = null;
      });
      if (_matched.length == _pairs.length) {
        Future.delayed(const Duration(milliseconds: 600), () {
          if (mounted) {
            widget.onFinish(_mistakes == 0 ? 3 : (_mistakes <= 2 ? 2 : 1));
          }
        });
      }
    } else {
      setState(() {
        _wrong = r;
        _mistakes++;
      });
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) setState(() => _wrong = null);
      });
    }
  }

  Offset? _anchor(GlobalKey key, bool right) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || stack == null) return null;
    final p = box.localToGlobal(
      Offset(right ? 0 : box.size.width, box.size.height / 2),
      ancestor: stack,
    );
    return p;
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _lines.isEmpty && _matched.isNotEmpty) setState(() {});
    });
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        const GamePrompt('Une cada uno con su pareja'),
        Stack(
          key: _stackKey,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _LinesPainter(_lines)),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      for (var i = 0; i < _pairs.length; i++)
                        Padding(
                          key: _leftKeys[i],
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _Chip(
                            text: _pairs[i].$1,
                            color: _matched.containsKey(i)
                                ? const Color(0xFFDFF5D8)
                                : (_selected == i
                                      ? const Color(0xFFFFF3C4)
                                      : Colors.white),
                            onTap: _matched.containsKey(i)
                                ? null
                                : () => setState(() => _selected = i),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 40),
                Expanded(
                  child: Column(
                    children: [
                      for (var j = 0; j < _right.length; j++)
                        Padding(
                          key: _rightKeys[j],
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _Chip(
                            text: _right[j],
                            color: _matched.containsValue(_right[j])
                                ? const Color(0xFFDFF5D8)
                                : (_wrong == _right[j]
                                      ? const Color(0xFFFDE0DE)
                                      : Colors.white),
                            onTap: () => _pickRight(_right[j]),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  List<(Offset, Offset)> get _lines => [
    for (final e in _matched.entries)
      if (_anchor(_leftKeys[e.key], false) case final a?)
        if (_anchor(_rightKeys[_right.indexOf(e.value)], true) case final b?)
          (a, b),
  ];
}

class _LinesPainter extends CustomPainter {
  _LinesPainter(this.lines);

  final List<(Offset, Offset)> lines;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF2E7D32)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in lines) {
      canvas.drawLine(a.translate(-6, -6), b.translate(6, -6), paint);
      canvas.drawCircle(b.translate(6, -6), 6, paint);
    }
  }

  @override
  bool shouldRepaint(_LinesPainter old) => true;
}

/// Jóvenes y adultos: ordenar los hechos de la zona arrastrándolos.
class OrdenarGame extends StatefulWidget {
  const OrdenarGame({super.key, required this.events, required this.onFinish});

  /// Hechos en el orden correcto.
  final List<String> events;
  final GameFinished onFinish;

  @override
  State<OrdenarGame> createState() => _OrdenarGameState();
}

class _OrdenarGameState extends State<OrdenarGame> {
  late final List<String> _items = _shuffled();
  int _tries = 0;
  bool? _ok;

  List<String> _shuffled() {
    final list = widget.events.toList();
    do {
      list.shuffle();
    } while (list.length > 1 && _same(list));
    return list;
  }

  bool _same(List<String> l) {
    for (var i = 0; i < l.length; i++) {
      if (l[i] != widget.events[i]) return false;
    }
    return true;
  }

  void _check() {
    _tries++;
    final ok = _same(_items);
    setState(() => _ok = ok);
    if (ok) {
      Future.delayed(const Duration(milliseconds: 700), () {
        if (mounted) widget.onFinish(_tries == 1 ? 3 : (_tries == 2 ? 2 : 1));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const GamePrompt('Ordena los hechos: el primero arriba'),
        Expanded(
          child: ReorderableListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            onReorderItem: (a, b) => setState(() {
              _items.insert(b, _items.removeAt(a));
              _ok = null;
            }),
            children: [
              for (var i = 0; i < _items.length; i++)
                Padding(
                  key: ValueKey(_items[i]),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _Card(
                    color: _ok == null
                        ? Colors.white
                        : (_items[i] == widget.events[i]
                              ? const Color(0xFFDFF5D8)
                              : const Color(0xFFFDE0DE)),
                    child: Row(
                      children: [
                        Text(
                          '${i + 1}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.gold,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _items[i],
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.drag_handle_rounded,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: AppButton(
            label: 'Comprobar',
            color: PlayfulColors.green,
            onPressed: _check,
          ),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.color = Colors.white});

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 2.5 : 1,
        ),
      ),
      child: child,
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.color, required this.onTap});

  final String text;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: _Card(
      color: color,
      child: SizedBox(
        width: double.infinity,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ),
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice({required this.text, required this.state, required this.onTap});

  final String text;

  /// 0 normal, 1 correcta, 2 elegida mal, 3 apagada.
  final int state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (state) {
      1 => (const Color(0xFF2E7D32), Colors.white),
      2 => (const Color(0xFFC62828), Colors.white),
      3 => (const Color(0xFFF1EEE8), AppColors.textSecondary),
      _ => (Colors.white, AppColors.textPrimary),
    };
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.goldSoft, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}
