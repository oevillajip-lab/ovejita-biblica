import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_dialog.dart';
import '../../core/ui/lamp_toast.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/profile/age_group.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/economy_icons.dart';
import '../../core/ui/rewards.dart';
import '../adventure/adventure_map.dart';
import '../bible/bible_reader_screen.dart';
import '../bible/bible_repository.dart';
import '../mascot/mascot_avatar.dart';
import '../../core/content/historias.dart';
import '../../core/content/story_catalog.dart';
import '../../games/mas_juegos.dart';
import '../story/story_player.dart';
import '../../games/bloques/bloques_game.dart';
import '../../games/escena/escena_game.dart';
import '../../games/honda/honda_game.dart';
import '../../games/oveja/oveja_game.dart';
import '../../games/rebano/rebano_game.dart';
import '../../games/toca/toca_game.dart';
import '../../games/atrapar/atrapar_game.dart';
import '../../games/carrera/carrera_game.dart';
import '../../games/elegir/elegir_game.dart';
import '../../games/mayores/mayores_games.dart';
import '../../games/memoria/memoria_game.dart';
import '../../games/rompecabezas/rompecabezas_game.dart';
import '../../games/comun/game_common.dart';
import '../../core/content/juegos_datos.dart';
import '../../core/ui/aviso_conexion.dart';
import '../album/descubiertos.dart';
import '../../core/mascot/reacciones.dart';
import '../../core/sound/sonidos.dart';
import '../../core/sound/musica.dart';

enum _Phase { intro, starting, between, playing, result }

/// Una de las pruebas de la parada.

enum _Kind {
  own,
  atrapar,
  carrera,
  elegir,
  tocar,
  oveja,
  escena,
  historia,
  bloques,
  honda,
  memoria,
  rompecabezas,
  accion,
  trivia,
  verdaderoFalso,
  completar,
  ordenar,
}

/// Una parada del mapa: la ovejita cuenta en una frase lo que pasa y
/// después se juegan 3 pruebas seguidas (4 en el desafío final de la zona,
/// que es su última parada). Empezar gasta una Lámpara; el premio grande es
/// solo la primera vez.
class StopGameScreen extends StatefulWidget {
  const StopGameScreen({
    super.key,
    required this.zone,
    required this.zoneNumber,
    required this.stopIndex,
    required this.globalIndex,
  });

  final MapZone zone;
  final int zoneNumber;

  /// Parada dentro de la zona y en todo el mapa.
  final int stopIndex;
  final int globalIndex;

  @override
  State<StopGameScreen> createState() => _StopGameScreenState();
}

class _StopGameScreenState extends State<StopGameScreen> {
  _Phase _phase = _Phase.intro;
  int? _playId;
  List<_Kind> _plan = const [];
  final List<int> _testStars = [];
  int _stars = 0;
  Map<String, dynamic>? _reward;
  bool _saving = false;
  int _round = 0;
  Future<Historia?>? _story;
  bool _saliendo = false;

  /// La historia se muestra solo con todos sus dibujos en el teléfono. Si
  /// falta algo y no se puede bajar, ya se avisó: se sale de la parada.
  Future<Historia?> _conRecursos(Historia? h) async {
    if (h == null || !mounted) return h;
    if (await asegurarRecursos(context, claves: h.recursos)) return h;
    if (mounted) {
      setState(() => _saliendo = true);
      Navigator.of(context).maybePop();
    }
    return null;
  }

  MapStop get _stop => widget.zone.stops[widget.stopIndex];

  /// La última parada de cada zona es su desafío final.
  bool get _isFinal => widget.stopIndex == widget.zone.stops.length - 1;

  List<String> get _books =>
      {for (final st in widget.zone.stops) st.bookId}.toList();

  List<_Kind> _makePlan(AgeGroup age) {
    final i = widget.stopIndex;
    // Una sola rueda de juegos distintos para todo el mapa: cada parada toma
    // los siguientes de la rueda, así ninguno se repite hasta que pasaron
    // todos (atrapar sale una sola vez por vuelta).
    if (age.isKid) {
      final little = age == AgeGroup.kids3to6;
      final wheel = <_Kind>[
        _Kind.atrapar,
        _Kind.carrera,
        _Kind.rompecabezas,
        _Kind.escena,
        little ? _Kind.oveja : _Kind.bloques,
        _Kind.elegir,
        _Kind.memoria,
        little ? _Kind.historia : _Kind.oveja,
        if (!little) _Kind.honda,
        if (!little) _Kind.historia,
      ];
      final perStop = _isFinal ? 4 : 3;
      final trivia = age == AgeGroup.kids7to11;
      final games = trivia ? perStop - 1 : perStop;
      final start = (widget.globalIndex * 3) % wheel.length;
      final picked = <_Kind>[];
      for (var k = 0; picked.length < games; k++) {
        final kind = wheel[(start + k) % wheel.length];
        if (!picked.contains(kind)) picked.add(kind);
      }
      if (trivia) picked.insert(1, _Kind.trivia);
      return picked;
    }
    if (_isFinal) {
      return [
        _Kind.trivia,
        _Kind.verdaderoFalso,
        _Kind.completar,
        _Kind.ordenar,
      ];
    }
    return [
      _Kind.trivia,
      i.isEven ? _Kind.verdaderoFalso : _Kind.completar,
      [
        _Kind.ordenar,
        _Kind.bloques,
        _Kind.memoria,
        _Kind.honda,
        _Kind.rompecabezas,
        _Kind.escena,
      ][widget.globalIndex % 6],
    ];
  }

  Future<void> _start() async {
    setState(() => _phase = _Phase.starting);
    final app = AppScope.of(context);
    final play = await app.startPlay('parada');
    if (!mounted) return;
    if (play.playId == null) {
      setState(() => _phase = _Phase.intro);
      showPlayError(context, play.error!);
      return;
    }
    // ¿Aparece una lamparita? La sortea el servidor y la entrega al
    // terminar la parada (se ve en el resultado).
    unawaited(app.sortearLampara(play.playId!));
    setState(() {
      _playId = play.playId;
      _plan = _makePlan(app.ageGroup);
      _testStars.clear();
      _reward = null;
      _round++;
      _phase = _Phase.playing;
    });
  }

  void _testDone(int stars) {
    _testStars.add(stars);
    if (_testStars.length < _plan.length) {
      setState(() => _phase = _Phase.between);
    } else {
      _finished();
    }
  }

  Future<void> _finished() async {
    final total = _testStars.fold<int>(0, (a, b) => a + b);
    final stars = (total / _testStars.length).round().clamp(0, 3);
    setState(() {
      _phase = _Phase.result;
      _stars = stars;
      _saving = true;
    });
    unawaited(Musica.instance.volverAlFondo());
    unawaited(Sonidos.instance.resultado(stars));
    final app = AppScope.of(context);
    final before = app.level.level;
    final data = await app.completeStop(_playId!, widget.globalIndex, stars);
    if (!mounted) return;
    setState(() {
      _reward = data;
      _saving = false;
    });
    if (((data?['lamps_awarded'] as num?) ?? 0) > 0) {
      unawaited(Sonidos.instance.tocar('lampara'));
    }
    final won = (data?['accessories_won'] as List?)?.length ?? 0;
    if (won > 0) {
      showGameToast(
        context,
        won == 1
            ? '¡Ganaste un accesorio nuevo! Míralo en el Armario.'
            : '¡Ganaste $won accesorios! Míralos en el Armario.',
        icon: const Icon(Icons.card_giftcard_rounded, color: Color(0xFFB4541E)),
        duration: const Duration(seconds: 5),
      );
    }
    final after = app.level.level;
    if (data != null && after > before) await showLevelUp(context, after);
  }

  /// Dibujos de esta parada para las cartas de memoria.
  List<String> get _stopPictures {
    final cfg = _stop.kidsGame;
    return {
      for (final k in const [
        'buenos',
        'correctos',
        'otros',
        'premios',
        'malos',
      ])
        for (final a in (cfg[k] as List? ?? const []).cast<String>())
          if (!a.startsWith('obstaculos/')) gameAsset(a),
    }.toList();
  }

  /// Juego de acción de la zona (carrera o atrapar) distinto al de esta parada.
  /// Juego propio de la parada; si es "atrapar" y la parada anterior de la
  /// zona también lo era, se corre en su lugar.
  Map<String, dynamic> get _ownGame {
    final cfg = _stop.kidsGame;
    final i = widget.stopIndex;
    if (cfg['tipo'] == 'atrapar' &&
        i > 0 &&
        widget.zone.stops[i - 1].kidsGame['tipo'] == 'atrapar') {
      return _carrera;
    }
    return cfg;
  }

  /// Juego de ese tipo: el de esta parada si coincide; si no, otro de la zona.
  Map<String, dynamic>? _ofType(String tipo) {
    if (_stop.kidsGame['tipo'] == tipo) return _stop.kidsGame;
    final stops = widget.zone.stops;
    for (var k = 1; k < stops.length; k++) {
      final st = stops[(widget.stopIndex + k) % stops.length];
      if (st.kidsGame['tipo'] == tipo) return st.kidsGame;
    }
    return null;
  }

  /// Una carrera de la zona o, si no tiene, una con fondo parecido.
  Map<String, dynamic> get _carrera {
    for (final st in widget.zone.stops) {
      if (st.kidsGame['tipo'] == 'carrera') return st.kidsGame;
    }
    // Carrera por defecto (contenido/recursos/assets/juegos/juegos.json).
    final fondos = JuegosDatos.lista('carrera_por_defecto.fondos');
    final f = fondos.isEmpty ? '' : fondos[widget.zoneNumber % fondos.length];
    return {
      'tipo': 'carrera',
      'pedido': JuegosDatos.texto('carrera_por_defecto.pedido') ?? '',
      'fondo': 'assets/juegos/fondos/carrera-$f.webp',
      'obstaculos': JuegosDatos.lista('carrera_por_defecto.obstaculos'),
      'premios': JuegosDatos.lista('carrera_por_defecto.premios'),
    };
  }

  Map<String, dynamic>? get _zoneAction {
    // Si el juego propio es de caer o es elegir, la acción es correr.
    final own = _ownGame['tipo'];
    if (own != 'carrera') return _carrera;
    for (final st in widget.zone.stops) {
      final t = st.kidsGame['tipo'];
      if ((t == 'carrera' || t == 'atrapar') && t != own) return st.kidsGame;
    }
    for (final st in widget.zone.stops) {
      final t = st.kidsGame['tipo'];
      if (t == 'carrera' || t == 'atrapar') return st.kidsGame;
    }
    return null;
  }

  Widget _kidsGame(
    Map<String, dynamic> cfg,
    AppScopeData s, {
    bool challenge = false,
  }) {
    final easy = s.ageGroup == AgeGroup.kids3to6;
    final key = ValueKey('$_round-${_testStars.length}');
    return switch (cfg['tipo']) {
      'atrapar' => AtraparGame(
        key: key,
        config: cfg,
        easy: easy,
        challenge: challenge,
        characterId: s.characterId,
        onFinish: _testDone,
      ),
      'carrera' => CarreraGame(
        key: key,
        config: cfg,
        easy: easy,
        challenge: challenge,
        characterId: s.characterId,
        onFinish: _testDone,
      ),
      _ => ElegirGame(key: key, config: cfg, easy: easy, onFinish: _testDone),
    };
  }

  int _level(AppScopeData s) => gameLevel(s.ageGroup);

  Widget _game(AppScopeData s) {
    final kids = s.ageGroup.isKid;
    final easy = s.ageGroup == AgeGroup.kids3to6;
    final key = ValueKey('$_round-${_testStars.length}');
    final kind = _plan[_testStars.length];
    // Música del juego de esta prueba (o la de historias).
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(Musica.instance.entrar(kind.name)),
    );
    switch (kind) {
      case _Kind.own:
        return _kidsGame(_ownGame, s, challenge: _isFinal);
      case _Kind.atrapar:
        return _kidsGame(
          _ofType('atrapar') ?? _carrera,
          s,
          challenge: _isFinal,
        );
      case _Kind.carrera:
        return _kidsGame(_carrera, s, challenge: _isFinal);
      case _Kind.elegir:
        return _kidsGame(_ofType('elegir') ?? _carrera, s);
      case _Kind.tocar:
        return TocaGame(key: key, level: _level(s), onFinish: _testDone);
      case _Kind.oveja:
        return RebanoGame(
          key: key,
          ageLevel: _level(s),
          startLevel: 1,
          showIntro: false,
          onRun: (
            stars, {
            required level,
            espigas = 0,
            talentos = 0,
            lamps = 0,
          }) => _testDone(stars),
        );
      case _Kind.bloques:
        return BloquesGame(key: key, level: _level(s), onFinish: _testDone);
      case _Kind.honda:
        return HondaGame(key: key, level: _level(s), onFinish: _testDone);
      case _Kind.escena:
        final e = escenaParaArmar(widget.zone.id);
        if (e == null) {
          return _level(s) == 0
              ? OvejaGame(key: key, level: 0, onFinish: _testDone)
              : BloquesGame(key: key, level: _level(s), onFinish: _testDone);
        }
        return EscenaGame(
          key: key,
          escena: e,
          level: _level(s),
          onFinish: _testDone,
        );
      case _Kind.historia:
        // Una historia distinta en cada parada (primero las no vistas).
        _story ??= StoryCatalog.pickFor(
          widget.zone.id,
          widget.globalIndex,
        ).then(_conRecursos);
        return FutureBuilder<Historia?>(
          key: key,
          future: _story,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (_saliendo) return const SizedBox.shrink();
            final h = snap.data;
            if (h == null) {
              // Zona sin historias: la parada sigue con lo demás.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _testDone(3);
              });
              return const SizedBox.shrink();
            }
            return StoryPlayer(
              historia: h,
              minSeconds: 3,
              onFinish: () async {
                // Personajes nuevos en la historia: aviso antes de seguir.
                await avisarPersonajesNuevos(context, h);
                if (mounted) _testDone(3);
              },
            );
          },
        );
      case _Kind.accion:
        final cfg = _zoneAction;
        if (cfg == null) return _kidsGame(_stop.kidsGame, s, challenge: true);
        return _kidsGame(cfg, s, challenge: true);
      case _Kind.memoria:
        return MemoriaGame(
          key: key,
          pairs: easy ? (_isFinal ? 4 : 3) : (kids ? 6 : 8),
          seconds: easy ? 75 : (kids ? 90 : 75),
          pictures: _stopPictures,
          onFinish: _testDone,
        );
      case _Kind.rompecabezas:
        final scenes = JuegosDatos.lista(
          'rompecabezas_por_zona.${widget.zone.id}',
        );
        if (scenes.isNotEmpty) {
          return RompecabezasGame(
            key: key,
            image: scenes[widget.stopIndex % scenes.length],
            side: easy ? (_isFinal ? 3 : 2) : (kids ? 3 : 4),
            seconds: easy ? 90 : (kids ? 120 : 150),
            source: const Rect.fromLTWH(0, 0, 1, 1),
            onFinish: _testDone,
          );
        }
        final img = widget.zone.image!;
        return RompecabezasGame(
          key: key,
          image: img,
          side: easy ? (_isFinal ? 3 : 2) : (kids ? 3 : 4),
          seconds: easy ? 90 : (kids ? 120 : 150),
          source: Rect.fromCenter(
            center: Offset(_stop.x, _stop.y),
            width: 0.85,
            height: 0.85 * widget.zone.width / widget.zone.height,
          ),
          onFinish: _testDone,
        );
      case _Kind.trivia:
        return TriviaStopGame(
          key: key,
          questions: widget.zone.questions,
          books: _books,
          formats: const ['opciones', 'quien_dijo'],
          count: _isFinal ? 4 : 3,
          seconds: kids ? 35 : 20,
          onFinish: _testDone,
        );
      case _Kind.verdaderoFalso:
        return TriviaStopGame(
          key: key,
          questions: widget.zone.questions,
          books: _books,
          formats: const ['verdadero_falso'],
          count: 4,
          seconds: 12,
          title: 'Verdadero o falso',
          onFinish: _testDone,
        );
      case _Kind.completar:
        return TriviaStopGame(
          key: key,
          questions: widget.zone.questions,
          books: _books,
          formats: const ['completar'],
          count: 3,
          seconds: 25,
          title: 'Completa el versículo',
          onFinish: _testDone,
        );
      case _Kind.ordenar:
        return OrdenarGame(
          key: key,
          events: [for (final st in widget.zone.stops) st.title],
          seconds: _isFinal ? 90 : 75,
          onFinish: _testDone,
        );
    }
  }

  Future<void> _readBible() async {
    final repo = BibleRepository();
    final book = await repo.book(_stop.bookId);
    if (book == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BibleReaderScreen(
          repository: repo,
          book: book,
          chapter: _stop.chapter,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = AppScopeData(app.ageGroup, app.mascot?.characterId ?? 'ovejita');
    return PopScope(
      // Durante las pruebas se pregunta antes de salir (la Lámpara ya se usó).
      canPop: _phase != _Phase.playing && _phase != _Phase.between,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await showGameDialog(
          context,
          title: '¿Salir de la parada?',
          message: 'Si sales ahora no se guarda el avance de esta parada.',
          confirmLabel: 'Salir',
          confirmColor: PlayfulColors.red,
          cancelLabel: 'Seguir jugando',
        );
        if (leave && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: _isFinal ? 'Desafío final' : widget.zone.name,
                  showHome: false,
                ),
                if (_phase == _Phase.playing || _phase == _Phase.between)
                  _TestDots(total: _plan.length, stars: _testStars),
                Expanded(
                  child: switch (_phase) {
                    _Phase.intro || _Phase.starting => _Intro(
                      stop: _stop,
                      isFinal: _isFinal,
                      tests: _makePlan(s.ageGroup).length,
                      characterId: s.characterId,
                      busy: _phase == _Phase.starting,
                      onPlay: _start,
                      onRead: _readBible,
                    ),
                    _Phase.playing => _game(s),
                    _Phase.between => _Between(
                      done: _testStars.length,
                      total: _plan.length,
                      lastStars: _testStars.last,
                      characterId: s.characterId,
                      onNext: () => setState(() => _phase = _Phase.playing),
                    ),
                    _Phase.result => _Result(
                      stars: _stars,
                      reward: _reward,
                      saving: _saving,
                      isFinal: _isFinal,
                      characterId: s.characterId,
                      onAgain: _start,
                      onMap: () => Navigator.of(context).pop(true),
                    ),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Puntitos arriba: una por prueba, con sus estrellas.
class _TestDots extends StatelessWidget {
  const _TestDots({required this.total, required this.stars});

  final int total;
  final List<int> stars;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < total; i++)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: i < stars.length
                    ? const Color(0xFFDFF5D8)
                    : (i == stars.length
                          ? Colors.white
                          : const Color(0xB3FFFFFF)),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: i == stars.length
                      ? const Color(0xFFFFB300)
                      : const Color(0x33000000),
                  width: i == stars.length ? 2 : 1,
                ),
              ),
              child: Text(
                i < stars.length
                    ? '★' * stars[i] + '☆' * (3 - stars[i])
                    : '${i + 1}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Between extends StatelessWidget {
  const _Between({
    required this.done,
    required this.total,
    required this.lastStars,
    required this.characterId,
    required this.onNext,
  });

  final int done;
  final int total;
  final int lastStars;
  final String characterId;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        children: [
          Center(
            child: MascotAvatar(
              characterId: characterId,
              mood: Reacciones.porEstrellas(lastStars),
              size: box.maxWidth * 0.42,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 3; i++)
                Icon(
                  i < lastStars
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  size: 52,
                  color: const Color(0xFFFFC93C),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              lastStars >= 2
                  ? '¡Muy bien! Vamos a la prueba ${done + 1} de $total.'
                  : 'Vamos a la prueba ${done + 1} de $total.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 18),
          AppButton(
            label: 'Seguir',
            color: PlayfulColors.green,
            icon: const Icon(Icons.play_arrow_rounded),
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

/// Datos del jugador que usan los juegos.
class AppScopeData {
  const AppScopeData(this.ageGroup, this.characterId);

  final AgeGroup ageGroup;
  final String characterId;
}

class _Intro extends StatelessWidget {
  const _Intro({
    required this.stop,
    required this.isFinal,
    required this.tests,
    required this.characterId,
    required this.busy,
    required this.onPlay,
    required this.onRead,
  });

  final MapStop stop;
  final bool isFinal;
  final int tests;
  final String characterId;
  final bool busy;
  final VoidCallback onPlay;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: playful ? PlayfulColors.outline : AppColors.goldSoft,
                width: playful ? 3 : 1,
              ),
            ),
            child: Column(
              children: [
                if (isFinal)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE08A),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'DESAFÍO FINAL DE LA ZONA',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                Text(
                  stop.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  stop.summary,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    height: 1.35,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Center(
            child: MascotAvatar(
              characterId: characterId,
              mood: MascotMood.greeting,
              talking: true,
              size: box.maxWidth * 0.45,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: GamePill(
              text: '$tests pruebas  ·  usa 1',
              trailing: const LamparaIcon(size: 22),
            ),
          ),
          const SizedBox(height: 8),
          AppButton(
            label: busy ? 'Encendiendo…' : '¡Jugar!',
            color: PlayfulColors.green,
            icon: const Icon(Icons.play_arrow_rounded),
            onPressed: busy ? null : onPlay,
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton.icon(
              onPressed: onRead,
              icon: const Icon(
                Icons.menu_book_rounded,
                color: AppColors.textPrimary,
              ),
              label: const Text(
                'Leer la historia en la Biblia',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xE6FFFFFF),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({
    required this.stars,
    required this.reward,
    required this.saving,
    required this.isFinal,
    required this.characterId,
    required this.onAgain,
    required this.onMap,
  });

  final int stars;
  final Map<String, dynamic>? reward;
  final bool saving;
  final bool isFinal;
  final String characterId;
  final VoidCallback onAgain;
  final VoidCallback onMap;

  @override
  Widget build(BuildContext context) {
    int n(String k) => (reward?[k] as num?)?.toInt() ?? 0;
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        children: [
          Center(
            child: MascotAvatar(
              characterId: characterId,
              // Triste si perdió, feliz si ganó, sorprendida si fue perfecto.
              mood: Reacciones.porEstrellas(stars),
              size: box.maxWidth * 0.45,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 3; i++)
                Icon(
                  i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 58,
                  color: const Color(0xFFFFC93C),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: saving
                ? const Center(child: CircularProgressIndicator())
                : reward == null
                ? const Text(
                    'No se pudo guardar tu avance. Revisa tu conexión y juega de nuevo.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      color: AppColors.textPrimary,
                    ),
                  )
                : Column(
                    children: [
                      Text(
                        stars == 0
                            ? '¡Casi! Necesitas al menos una estrella.'
                            : reward!['first_time'] == true
                            ? (isFinal
                                  ? '¡Zona completada!'
                                  : '¡Parada completada!')
                            : '¡Bien jugado!',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (reward!['pending'] == true && stars > 0)
                        const PremioPendienteAviso()
                      else if (stars > 0 &&
                          reward!['first_time'] != true &&
                          n('steps_awarded') == 0)
                        const Text(
                          'Los premios se ganan la primera vez que completas la parada.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      if (reward!['pending'] != true)
                        RewardRow(
                          steps: n('steps_awarded'),
                          espigas: n('espigas_awarded'),
                          talentos: n('talentos_awarded'),
                          lamps: n('lamps_awarded'),
                          alignment: MainAxisAlignment.center,
                          size: 22,
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 18),
          AppButton(
            label: 'Volver al mapa',
            color: PlayfulColors.green,
            onPressed: saving ? null : onMap,
          ),
          const SizedBox(height: 10),
          AppButton(
            label: stars == 0 ? 'Intentar de nuevo' : 'Jugar otra vez',
            compact: true,
            color: PlayfulColors.blue,
            onPressed: saving ? null : onAgain,
          ),
        ],
      ),
    );
  }
}
