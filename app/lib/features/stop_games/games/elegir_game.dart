import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_style.dart';
import '../../../core/ui/game_image.dart';
import 'game_common.dart';

/// Niños: "¡Sube a los leones al arca!" → tocar los dibujos correctos entre
/// varios. Los aciertos se marcan en verde; un error hace temblar el dibujo.
class ElegirGame extends StatefulWidget {
  const ElegirGame({
    super.key,
    required this.config,
    required this.easy,
    required this.onFinish,
  });

  final Map<String, dynamic> config;
  final bool easy;
  final GameFinished onFinish;

  @override
  State<ElegirGame> createState() => _ElegirGameState();
}

class _ElegirGameState extends State<ElegirGame> {
  late final List<String> _correct = (widget.config['correctos'] as List)
      .cast<String>();
  late final List<String> _items;
  final Set<String> _found = {};
  String? _wrong;
  int _mistakes = 0;

  @override
  void initState() {
    super.initState();
    final others = (widget.config['otros'] as List).cast<String>().toList()
      ..shuffle();
    final total = widget.easy ? 4 : 6;
    _items = [..._correct, ...others.take(math.max(0, total - _correct.length))]
      ..shuffle();
  }

  void _tap(String item) {
    if (_found.contains(item)) return;
    if (_correct.contains(item)) {
      setState(() => _found.add(item));
      if (_found.length == _correct.length) {
        Future.delayed(const Duration(milliseconds: 700), () {
          if (mounted) {
            widget.onFinish(_mistakes == 0 ? 3 : (_mistakes <= 2 ? 2 : 1));
          }
        });
      }
    } else {
      setState(() {
        _wrong = item;
        _mistakes++;
      });
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) setState(() => _wrong = null);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cols = widget.easy ? 2 : 3;
    return Column(
      children: [
        GamePrompt(
          widget.config['pedido'] as String,
          trailing: Text(
            '${_found.length}/${_correct.length}',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Color(0xFF2E7D32),
            ),
          ),
        ),
        Expanded(
          child: GridView.count(
            crossAxisCount: cols,
            padding: const EdgeInsets.all(16),
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            children: [
              for (final item in _items)
                _Tile(
                  asset: gameAsset(item),
                  found: _found.contains(item),
                  wrong: _wrong == item,
                  onTap: () => _tap(item),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.asset,
    required this.found,
    required this.wrong,
    required this.onTap,
  });

  final String asset;
  final bool found;
  final bool wrong;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        key: ValueKey(wrong),
        tween: Tween(begin: 0, end: wrong ? 1 : 0),
        duration: const Duration(milliseconds: 450),
        builder: (context, t, child) => Transform.translate(
          offset: Offset(math.sin(t * math.pi * 6) * 10 * (1 - t), 0),
          child: child,
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: found
                ? const Color(0xFFDFF5D8)
                : (wrong ? const Color(0xFFFDE0DE) : Colors.white),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: found
                  ? const Color(0xFF2E7D32)
                  : (wrong ? const Color(0xFFC62828) : PlayfulColors.outline),
              width: 3,
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(child: GameImage(asset)),
              if (found)
                const Positioned(
                  right: 0,
                  top: 0,
                  child: Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF2E7D32),
                    size: 30,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
