import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/content/personajes.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../features/mascot/mascot_avatar.dart';
import '../comun/game_kit.dart';
import '../comun/marcador.dart';
import '../../core/resources/recursos.dart';
import '../../core/content/juegos_datos.dart';
import '../../features/adventure/adventure_map.dart';
import '../../core/sound/vibrar.dart';
import '../../core/interfaz/interfaz.dart';

/// ¿Dónde está la ovejita? (Lucas 2:41-52: Jesús se quedó en el templo y
/// María y José lo buscaron). Cada escena se arma sola: fondo de una zona y
/// muchas cosas, personas y animales al azar. Tu ovejita se esconde asomando
/// detrás de algo. Tres escenas por partida.
class EncuentraGame extends StatefulWidget {
  const EncuentraGame({
    super.key,
    required this.ageLevel,
    required this.startLevel,
    required this.onRun,
    this.showIntro = true,
  });

  final int ageLevel;
  final int startLevel;
  final RunFinished onRun;
  final bool showIntro;

  @override
  State<EncuentraGame> createState() => _EncuentraGameState();
}

class _Item {
  _Item(this.path, this.x, this.y, this.size, {this.flip = false});
  final String path;
  final double x, y, size; // centro (0..1) y tamaño (fracción del ancho)
  final bool flip;
}

class _EncuentraGameState extends State<EncuentraGame> {
  // Dibujos del juego (contenido/recursos/assets/juegos/juegos.json).
  final _hide = JuegosDatos.lista('encuentra.escondites');
  final _animals = JuegosDatos.lista('encuentra.animales');
  final _food = JuegosDatos.lista('encuentra.comida');

  String _pick(List<String> l) => l[_rnd.nextInt(l.length)];

  final _rnd = math.Random();
  bool _intro = true, _over = false;
  int _round = 0, _found = 0;
  final List<_Item> _items = [];
  late _Item _cover;
  Offset _ovi = Offset.zero;
  double _oviSize = 0.14;
  String _bg = '';
  Timer? _timer;
  double _left = 30;
  String? _banner;
  bool _foundNow = false;
  final List<Offset> _misses = [];

  int get _lvl => widget.startLevel;

  @override
  void initState() {
    super.initState();
    if (!widget.showIntro) _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    _intro = false;
    _newScene();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (_over || _foundNow) return;
      setState(() => _left -= 0.1);
      if (_left <= 0) _next(false);
    });
    setState(() {});
  }

  void _newScene() {
    _items.clear();
    _misses.clear();
    _foundNow = false;
    // Fondo: el mapa de una zona cualquiera (del archivo del mapa).
    final fondos = [
      for (final z in AdventureMap.cached?.zones ?? const <MapZone>[]) ?z.image,
    ];
    _bg = fondos.isEmpty ? '' : fondos[_rnd.nextInt(fondos.length)];
    _left = (32 - _lvl * 0.8 - widget.ageLevel * 2).clamp(14, 34).toDouble();
    final count = math.min(48, 14 + _lvl * 3 + widget.ageLevel * 3);
    _oviSize = (0.15 - _lvl * 0.004 - widget.ageLevel * 0.008).clamp(
      0.08,
      0.15,
    );
    // Rejilla con un poco de desorden, para que todo quede repartido.
    final colsN = (math.sqrt(count) * 0.8).ceil();
    final rowsN = (count / colsN).ceil();
    final cells = <(int, int)>[
      for (var r = 0; r < rowsN; r++)
        for (var c = 0; c < colsN; c++) (r, c),
    ]..shuffle(_rnd);
    final distractors = _lvl >= 3 ? math.min(4, _lvl ~/ 3) : 0;
    for (var i = 0; i < count && i < cells.length; i++) {
      final (r, c) = cells[i];
      final x = (c + 0.5 + (_rnd.nextDouble() - 0.5) * 0.7) / colsN;
      final y =
          0.08 + (r + 0.5 + (_rnd.nextDouble() - 0.5) * 0.6) / rowsN * 0.88;
      final k = _rnd.nextDouble();
      String path;
      double size;
      if (i < distractors) {
        path =
            '$mundo/${['oveja-1', 'oveja-crema', 'oveja-gris'][_rnd.nextInt(3)]}.png';
        size = _oviSize * 1.1;
      } else if (k < 0.35) {
        path = '$mundo/${_pick(_hide)}.png';
        size = 0.17 + _rnd.nextDouble() * 0.06;
      } else if (k < 0.6) {
        path = 'assets/juegos/animales/${_pick(_animals)}.png';
        size = 0.13 + _rnd.nextDouble() * 0.05;
      } else if (k < 0.8) {
        path = personajes[_rnd.nextInt(personajes.length)].imagen;
        size = 0.15 + _rnd.nextDouble() * 0.04;
      } else {
        path = 'assets/juegos/comida/${_pick(_food)}.png';
        size = 0.08 + _rnd.nextDouble() * 0.04;
      }
      _items.add(
        _Item(
          path,
          x.clamp(0.06, 0.94),
          y.clamp(0.08, 0.96),
          size,
          flip: _rnd.nextBool(),
        ),
      );
    }
    // Elige un escondite grande y pone a la ovejita asomando detrás.
    final covers = _items
        .where((it) => it.path.startsWith(mundo) && !it.path.contains('oveja'))
        .toList();
    _cover = covers.isNotEmpty
        ? covers[_rnd.nextInt(covers.length)]
        : _items.first;
    final side = _rnd.nextInt(3); // 0 izquierda, 1 arriba, 2 derecha
    final peek = _cover.size * 0.42;
    _ovi = Offset(
      _cover.x +
          (side == 0
              ? -peek
              : (side == 2 ? peek : (_rnd.nextDouble() - 0.5) * 0.04)),
      _cover.y - (side == 1 ? _cover.size * 0.42 : _cover.size * 0.12),
    );
    final cartel = Interfaz.f(
      'encuentra.encuentra_game.escena_de_3',
      'Escena {1} de 3',
      [_round + 1],
    );
    _banner = cartel;
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted && _banner == cartel) {
        setState(() => _banner = null);
      }
    });
  }

  void _tap(Offset p, Size s) {
    if (_over || _foundNow || _intro) return;
    final rel = Offset(p.dx / s.width, p.dy / s.width);
    final oviCenter = Offset(_ovi.dx, _ovi.dy * s.height / s.width);
    if ((rel - oviCenter).distance < _oviSize * 0.6) {
      _foundNow = true;
      _found++;
      Marcador.instancia.sumar('encontrada');
      setState(
        () => _banner = Interfaz.t(
          'encuentra.encuentra_game.la_encontraste',
          '¡La encontraste!',
        ),
      );
      Future.delayed(const Duration(milliseconds: 1200), () => _next(true));
    } else {
      _left = math.max(0, _left - 2);
      Vibrar.suave();
      setState(() => _misses.add(Offset(p.dx / s.width, p.dy / s.height)));
    }
  }

  void _next(bool _) {
    if (!mounted || _over) return;
    _round++;
    if (_round >= 3) return _end();
    setState(_newScene);
  }

  void _end() {
    _over = true;
    _timer?.cancel();
    setState(
      () => _banner = Interfaz.f(
        'encuentra.encuentra_game.encontraste_de_3',
        'Encontraste {1} de 3',
        [_found],
      ),
    );
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) {
        widget.onRun(
          _found,
          level: _found == 3 ? _lvl + 1 : _lvl,
          espigas: _found * 2,
          talentos: _found == 3 ? 1 : 0,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.maybeOf(context);
    final c = app?.mascot?.characterId ?? 'ovejita';
    if (_intro) {
      return GameIntro(
        title: Interfaz.t(
          'encuentra.encuentra_game.donde_esta_la_ovejita',
          '¿Dónde está la ovejita?',
        ),
        reference: Interfaz.t(
          'encuentra.encuentra_game.lucas_2_41_52',
          'Lucas 2:41-52',
        ),
        story: Interfaz.t(
          'encuentra.encuentra_game.cuando_jesus_tenia_12_anos_se',
          'Cuando Jesús tenía 12 años, se quedó en el templo de Jerusalén y María y José lo buscaron por todas partes. ¡Ahora tu ovejita se escondió! Búscala entre la gente, los animales y las cosas.',
        ),
        level: _lvl,
        art: MascotAvatar(characterId: c, mood: MascotMood.thinking, size: 140),
        tips: [
          (
            Icons.search_rounded,
            Interfaz.t(
              'encuentra.encuentra_game.busca_a_tu_ovejita_siempre_esta',
              'Busca a tu ovejita: siempre está asomando detrás de algo.',
            ),
          ),
          (
            Icons.touch_app_rounded,
            Interfaz.t(
              'encuentra.encuentra_game.tocala_para_encontrarla',
              'Tócala para encontrarla.',
            ),
          ),
          (
            Icons.timer_rounded,
            Interfaz.t(
              'encuentra.encuentra_game.si_tocas_en_otro_lado_pierdes',
              'Si tocas en otro lado, pierdes 2 segundos.',
            ),
          ),
          (
            Icons.pets_rounded,
            Interfaz.t(
              'encuentra.encuentra_game.cuidado_a_veces_hay_otras_ovejas',
              'Cuidado: a veces hay otras ovejas parecidas.',
            ),
          ),
        ],
        onStart: _start,
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          child: Row(
            children: [
              HudChip(
                icon: const Icon(Icons.search_rounded, size: 20),
                text: '$_found/3',
                width: 74,
              ),
              const Spacer(),
              HudChip(
                icon: const Icon(Icons.flag_rounded, size: 20),
                text: '$_lvl',
                width: 64,
              ),
              const SizedBox(width: 6),
              HudChip(
                icon: const Icon(Icons.timer_rounded, size: 20),
                text: '${_left.ceil()}',
                width: 70,
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final s = Size(box.maxWidth, box.maxHeight);
              Widget place(_Item it, Widget child) => Positioned(
                left: (it.x - it.size / 2) * s.width,
                top: it.y * s.height - it.size * s.width * 0.85,
                width: it.size * s.width,
                height: it.size * s.width,
                child: it.flip
                    ? Transform.flip(flipX: true, child: child)
                    : child,
              );
              final ordered = [..._items]..sort((a, b) => a.y.compareTo(b.y));
              final children = <Widget>[];
              for (final it in ordered) {
                if (identical(it, _cover)) {
                  // La ovejita va justo detrás de su escondite.
                  children.add(
                    Positioned(
                      left: (_ovi.dx - _oviSize / 2) * s.width,
                      top: _ovi.dy * s.height - _oviSize * s.width * 0.85,
                      width: _oviSize * s.width,
                      height: _oviSize * s.width,
                      child: MascotAvatar(
                        characterId: c,
                        mood: _foundNow
                            ? MascotMood.celebrating
                            : MascotMood.happy,
                        accessories:
                            app?.mascot?.equippedAccessories ?? const {},
                        size: _oviSize * s.width,
                      ),
                    ),
                  );
                }
                children.add(
                  place(
                    it,
                    Image(
                      image: Recursos.instance.imagen(it.path),
                      fit: BoxFit.contain,
                    ),
                  ),
                );
              }
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _tap(d.localPosition, s),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Opacity(
                          opacity: 0.55,
                          child: Transform.scale(
                            scale: 1.08,
                            child: Image(
                              image: Recursos.instance.imagen(_bg),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                      ...children,
                      for (final m in _misses)
                        Positioned(
                          left: m.dx * s.width - 16,
                          top: m.dy * s.height - 16,
                          child: const Icon(
                            Icons.close_rounded,
                            color: Color(0xFFE53935),
                            size: 32,
                          ),
                        ),
                      if (_foundNow)
                        Positioned(
                          left: (_ovi.dx - _oviSize) * s.width,
                          top: _ovi.dy * s.height - _oviSize * s.width * 1.4,
                          width: _oviSize * 2 * s.width,
                          height: _oviSize * 2 * s.width,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFF43A047),
                                  width: 5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (_banner != null) GameBanner(_banner!),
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
