import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/resources/recursos.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/game_image.dart';
import '../comun/game_common.dart';
import '../comun/game_kit.dart';
import '../../core/interfaz/interfaz.dart';

/// Todos los dibujos de los juegos que sirven para cartas de memoria.
/// Se leen de la lista de archivos del servidor y de la app, así un dibujo
/// nuevo aparece solo en el juego.
Future<List<String>> memoryPictures() async {
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  final folders = RegExp(
    r'^assets/juegos/(animales|mar|comida|objetos|premios)/[^/]+\.(png|webp|svg)$',
  );
  final todas = {...manifest.listAssets(), ...await Recursos.instance.claves()};
  return todas.where(folders.hasMatch).toList()..sort();
}

/// Memoria: se dan vuelta dos cartas; si son iguales quedan a la vista.
/// Tiene reloj: si se acaba, cuentan las parejas encontradas.
class MemoriaGame extends StatefulWidget {
  MemoriaGame({
    super.key,
    required this.pairs,
    required this.seconds,
    required this.onFinish,
    this.pictures,
    String? prompt,
    this.semilla,
    this.onDesafio,
  }) : prompt =
           prompt ??
           Interfaz.t(
             'memoria.memoria_game.encuentra_las_parejas',
             'Encuentra las parejas',
           );

  /// Cantidad de parejas (3 = 6 cartas).
  final int pairs;
  final int seconds;
  final GameFinished onFinish;

  /// Dibujos para elegir (si es null, todos los de los juegos).
  final List<String>? pictures;
  final String prompt;

  /// Desafío: las mismas cartas en el mismo orden para los dos jugadores.
  final int? semilla;

  /// Desafío: al terminar se manda el tiempo (gana el más rápido).
  final DesafioTerminado? onDesafio;

  @override
  State<MemoriaGame> createState() => _MemoriaGameState();
}

class _MemoriaGameState extends State<MemoriaGame> {
  late final _rnd = math.Random(widget.semilla);

  /// Tiempo de juego desde que se reparten las cartas.
  final _reloj = Stopwatch();
  List<String>? _cards;
  final Set<int> _matched = {};
  final List<int> _open = [];
  int _moves = 0;
  bool _over = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  Future<void> _deal() async {
    var pool = widget.pictures ?? await memoryPictures();
    if (pool.isEmpty) pool = await memoryPictures();
    pool = pool.toSet().toList()..shuffle(_rnd);
    // Si hay pocos dibujos se completa con todos.
    if (pool.length < widget.pairs) {
      final all = (await memoryPictures())..shuffle(_rnd);
      pool = {...pool, ...all}.toList();
    }
    final chosen = pool.take(widget.pairs).toList();
    if (!mounted) return;
    setState(() => _cards = [...chosen, ...chosen]..shuffle(_rnd));
    _reloj.start();
  }

  Future<void> _flip(int i) async {
    final cards = _cards!;
    if (_over || _busy || _matched.contains(i) || _open.contains(i)) return;
    setState(() => _open.add(i));
    if (_open.length < 2) return;
    _moves++;
    final a = _open[0], b = _open[1];
    if (cards[a] == cards[b]) {
      setState(() {
        _matched
          ..add(a)
          ..add(b);
        _open.clear();
      });
      if (_matched.length == cards.length) _end(allFound: true);
    } else {
      _busy = true;
      await Future<void>.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;
      setState(() {
        _open.clear();
        _busy = false;
      });
    }
  }

  void _end({required bool allFound}) {
    if (_over) return;
    _over = true;
    _reloj.stop();
    final desafio = widget.onDesafio;
    if (desafio != null) {
      final marca = MarcaDesafio(
        ms: _reloj.elapsedMilliseconds,
        extra: _moves,
        completo: allFound,
        datos: {'parejas': _matched.length ~/ 2},
      );
      Future.delayed(const Duration(milliseconds: 700), () {
        if (mounted) desafio(marca);
      });
      return;
    }
    final found = _matched.length ~/ 2;
    int stars;
    if (allFound) {
      // Movimientos "perfectos" = parejas; se permite un margen.
      final extra = _moves - widget.pairs;
      stars = extra <= widget.pairs ~/ 2 + 1
          ? 3
          : (extra <= widget.pairs ? 2 : 1);
    } else {
      final ratio = found / widget.pairs;
      stars = ratio >= 0.7 ? 2 : (ratio >= 0.3 ? 1 : 0);
    }
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) widget.onFinish(stars);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cards = _cards;
    if (cards == null) return const Center(child: CircularProgressIndicator());
    final n = cards.length;
    final cols = n <= 6 ? 2 : (n <= 12 ? 3 : (n <= 20 ? 4 : 5));
    final rows = (n / cols).ceil();
    return Column(
      children: [
        GamePrompt(
          widget.prompt,
          trailing: Text(
            '${_matched.length ~/ 2}/${widget.pairs}',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Color(0xFF2E7D32),
            ),
          ),
        ),
        GameClock(
          seconds: widget.seconds,
          running: !_over,
          onEnd: () => _end(allFound: false),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              const gap = 10.0;
              final cw = (box.maxWidth - 24 - gap * (cols - 1)) / cols;
              final ch = (box.maxHeight - 16 - gap * (rows - 1)) / rows;
              final side = math.min(cw, ch);
              return Center(
                child: Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  alignment: WrapAlignment.center,
                  children: [
                    for (var i = 0; i < n; i++)
                      SizedBox.square(
                        dimension: side,
                        child: _MemoryCard(
                          asset: cards[i],
                          faceUp: _open.contains(i) || _matched.contains(i),
                          matched: _matched.contains(i),
                          onTap: () => _flip(i),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MemoryCard extends StatelessWidget {
  const _MemoryCard({
    required this.asset,
    required this.faceUp,
    required this.matched,
    required this.onTap,
  });

  final String asset;
  final bool faceUp;
  final bool matched;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: faceUp ? 1 : 0),
        duration: const Duration(milliseconds: 280),
        builder: (context, t, _) {
          final showFace = t >= 0.5;
          final angle = t * math.pi;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0015)
              ..rotateY(angle),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()..rotateY(showFace ? math.pi : 0),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: showFace
                      ? (matched ? const Color(0xFFDFF5D8) : Colors.white)
                      : (playful ? PlayfulColors.purple : AppColors.gold),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: matched
                        ? const Color(0xFF2E7D32)
                        : (playful
                              ? PlayfulColors.outline
                              : AppColors.goldSoft),
                    width: playful ? 3 : 1.5,
                  ),
                ),
                child: showFace
                    ? GameImage(asset)
                    : const FittedBox(
                        child: Icon(
                          Icons.auto_awesome_rounded,
                          color: Color(0xCCFFFFFF),
                        ),
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}
