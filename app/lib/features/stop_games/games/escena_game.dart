import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/content/personajes.dart';
import 'game_common.dart';
import '../../../core/resources/recursos.dart';

/// Una escena para armar arrastrando a cada personaje a su lugar.
class Escena {
  const Escena(this.titulo, this.fondo, this.lugares);

  final String titulo;
  final String fondo;

  /// Personaje y su lugar (centro, de 0 a 1) en la escena.
  final List<(String, double, double)> lugares;
}

/// Escenas por zona. El nacimiento (Lucas 2) lo comparten todas las iglesias.
const escenasParaArmar = <String, Escena>{
  'eden': Escena('Arma el jardín del Edén', 'assets/escenas/eden.jpg', [
    ('adan', 0.3, 0.55),
    ('eva', 0.62, 0.55),
    ('serpiente', 0.85, 0.75),
  ]),
  'diluvio': Escena('Arma la escena del arca', 'assets/escenas/arca_noe.jpg', [
    ('noe', 0.8, 0.62),
    ('esposa_noe', 0.58, 0.66),
  ]),
  'abraham': Escena(
    'Arma la familia de Abraham',
    'assets/mapa/zonas/03-abraham.webp',
    [('abraham', 0.25, 0.55), ('sara', 0.5, 0.55), ('isaac', 0.75, 0.6)],
  ),
  'belen': Escena(
    'Arma el nacimiento de Jesús',
    'assets/mapa/zonas/09-belen.webp',
    [
      ('jesus_bebe', 0.5, 0.72),
      ('maria', 0.3, 0.55),
      ('jose_esposo_de_maria', 0.7, 0.55),
      ('angel_cantor', 0.5, 0.2),
      ('pastor_belen', 0.12, 0.62),
      ('sabio_oro', 0.88, 0.62),
    ],
  ),
  'galilea': Escena(
    'Arma la escena junto al lago',
    'assets/mapa/zonas/10-galilea.webp',
    [('jesus', 0.5, 0.5), ('pedro', 0.22, 0.58), ('andres', 0.78, 0.58)],
  ),
};

/// Arrastrar cada personaje a su silueta en la escena. Gana más estrellas
/// cuanto más rápido.
class EscenaGame extends StatefulWidget {
  const EscenaGame({
    super.key,
    required this.escena,
    required this.level,
    required this.onFinish,
  });

  final Escena escena;
  final int level;
  final GameFinished onFinish;

  @override
  State<EscenaGame> createState() => _EscenaGameState();
}

class _EscenaGameState extends State<EscenaGame> {
  final Set<String> _placed = {};
  late final List<String> _tray = [for (final l in widget.escena.lugares) l.$1]
    ..shuffle();
  late final int _seconds = widget.level == 0 ? 90 : 60;
  double _elapsed = 0;
  Timer? _timer;
  bool _over = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      _elapsed += 0.2;
      if (_elapsed >= _seconds) _end();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _end() {
    if (_over) return;
    _over = true;
    _timer?.cancel();
    final all = _placed.length == widget.escena.lugares.length;
    final t = _elapsed / _seconds;
    final stars = !all ? (_placed.isEmpty ? 0 : 1) : (t < 0.5 ? 3 : 2);
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) widget.onFinish(stars);
    });
  }

  String _name(String id) => personajes.firstWhere((p) => p.id == id).nombre;

  @override
  Widget build(BuildContext context) {
    final left = math.max(0, _seconds - _elapsed.ceil());
    return Column(
      children: [
        GamePrompt(
          widget.escena.titulo,
          trailing: Text(
            '${left}s',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final side = math.min(box.maxWidth - 16, box.maxHeight);
              final slot = side * 0.24;
              return Center(
                child: Container(
                  width: side,
                  height: side,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFF5D4037),
                      width: 3,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Opacity(
                            opacity: 0.5,
                            child: Image(
                              image: Recursos.instance.imagen(
                                widget.escena.fondo,
                              ),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        for (final (id, x, y) in widget.escena.lugares)
                          Positioned(
                            left: x * side - slot / 2,
                            top: y * side - slot / 2,
                            width: slot,
                            height: slot,
                            child: DragTarget<String>(
                              onWillAcceptWithDetails: (d) => d.data == id,
                              onAcceptWithDetails: (_) {
                                setState(() => _placed.add(id));
                                final all = widget.escena.lugares.length;
                                if (_placed.length == all) {
                                  _end();
                                }
                              },
                              builder: (context, cand, _) =>
                                  _placed.contains(id)
                                  ? _PopImage(path: 'assets/personajes/$id.png')
                                  : Opacity(
                                      opacity: cand.isNotEmpty ? 0.7 : 0.35,
                                      child: ColorFiltered(
                                        colorFilter: const ColorFilter.mode(
                                          Colors.black,
                                          BlendMode.srcIn,
                                        ),
                                        child: Image(
                                          image: Recursos.instance.imagen(
                                            'assets/personajes/$id.png',
                                          ),
                                        ),
                                      ),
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
        SizedBox(
          height: 118,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            children: [
              for (final id in _tray.where((id) => !_placed.contains(id)))
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Draggable<String>(
                    data: id,
                    feedback: SizedBox(
                      width: 110,
                      height: 110,
                      child: Image(
                        image: Recursos.instance.imagen(
                          'assets/personajes/$id.png',
                        ),
                      ),
                    ),
                    childWhenDragging: const SizedBox(width: 86),
                    child: Container(
                      width: 86,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFF5D4037),
                          width: 2,
                        ),
                      ),
                      child: Column(
                        children: [
                          Expanded(
                            child: Image(
                              image: Recursos.instance.imagen(
                                'assets/personajes/$id.png',
                              ),
                            ),
                          ),
                          Text(
                            _name(id),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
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

class _PopImage extends StatelessWidget {
  const _PopImage({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0.5, end: 1),
    duration: const Duration(milliseconds: 400),
    curve: Curves.easeOutBack,
    builder: (context, s, c) => Transform.scale(scale: s, child: c),
    child: Image(image: Recursos.instance.imagen(path)),
  );
}
