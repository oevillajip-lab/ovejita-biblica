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
import 'nota_parada.dart';
import '../../core/ui/diseno.dart';
import 'secuencia_parada.dart';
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
import '../../games/comun/juntables.dart';
import '../../core/content/juegos_datos.dart';
import '../../core/ui/aviso_conexion.dart';
import '../album/descubiertos.dart';
import '../../core/mascot/reacciones.dart';
import '../../core/sound/sonidos.dart';
import '../../core/sound/musica.dart';
import '../../core/app_state.dart';
import '../../core/errores/errores.dart';
import '../../core/servidor/eventos.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';

part 'partes/juegos.dart';
part 'widgets/pantallas.dart';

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
    this.secreta,
  });

  /// Misión secreta del servidor: usa los juegos de esta parada, no gasta
  /// Lámpara ni mueve el mapa, y su premio se cobra una sola vez.
  final MisionSecreta? secreta;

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
  final List<Map<String, Object>> _pruebas = [];

  /// Espigas y talentos juntados en la prueba que se está jugando (van con
  /// la prueba; el servidor los paga con tope).
  int _juntadoEsp = 0;
  int _juntadoTal = 0;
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

  MapStop get _stop {
    final base = widget.zone.stops[widget.stopIndex];
    final m = widget.secreta;
    if (m == null) return base;
    return MapStop(
      title: m.titulo,
      summary: m.texto.isEmpty ? base.summary : m.texto,
      bookId: base.bookId,
      chapter: base.chapter,
      x: base.x,
      y: base.y,
      kidsGame: base.kidsGame,
    );
  }

  /// La última parada de cada zona es su desafío final.
  bool get _isFinal =>
      widget.secreta == null &&
      widget.stopIndex == widget.zone.stops.length - 1;

  List<String> get _books =>
      {for (final st in widget.zone.stops) st.bookId}.toList();

  Future<void> _start() async {
    final app = AppScope.of(context);
    if (widget.secreta != null) {
      setState(() {
        _playId = 0;
        _plan = _makePlan(app.ageGroup);
        _testStars.clear();
        _reward = null;
        _round++;
        _phase = _Phase.playing;
      });
      return;
    }
    setState(() => _phase = _Phase.starting);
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
    // Lo que ya había hecho en esta parada antes de salir.
    final plan = _makePlan(app.ageGroup);
    var hechas = await app.paradaRetomar(widget.globalIndex);
    if (!mounted) return;
    // Si la secuencia se acortó desde el servidor, lo guardado puede ser más
    // largo que el plan de ahora. Se recorta en vez de dar la parada por
    // terminada: si no, el que la dejó a medias no la puede volver a jugar.
    if (hechas.length > plan.length) hechas = hechas.take(plan.length).toList();
    setState(() {
      _playId = play.playId;
      _plan = plan;
      _testStars
        ..clear()
        ..addAll(hechas.map((h) => (h['e'] as num?)?.toInt() ?? 0));
      _pruebas
        ..clear()
        ..addAll(hechas);
      _reward = null;
      _round++;
      _phase = _Phase.playing;
    });
  }

  /// Un juego de la prueba juntó una espiga o un talento.
  void _juntar(Juntable que) {
    if (que == Juntable.talento) {
      _juntadoTal++;
    } else {
      _juntadoEsp++;
    }
  }

  void _testDone(int stars) {
    // Un juego que avisa dos veces no suma dos pruebas ni se sale del plan.
    if (_testStars.length >= _plan.length) return;
    // Cada prueba queda anotada con su tipo: la nota de la parada la saca el
    // servidor con ese detalle (ver «aventura.aprobar» en app_config).
    final hecha = <String, Object>{
      'j': _plan[_testStars.length].name,
      'e': stars,
      if (_juntadoEsp > 0) 'esp': _juntadoEsp,
      if (_juntadoTal > 0) 'tal': _juntadoTal,
    };
    _juntadoEsp = 0;
    _juntadoTal = 0;
    _pruebas.add(hecha);
    _testStars.add(stars);
    // Y se guarda en el servidor apenas termina, para poder salir y volver.
    if (widget.secreta == null) {
      unawaited(AppScope.of(context).paradaAvance(widget.globalIndex, hecha));
    }
    if (_testStars.length < _plan.length) {
      setState(() => _phase = _Phase.between);
    } else {
      _finished();
    }
  }

  Future<void> _finished() async {
    final stars = notaDeLaParada(_pruebas);
    setState(() {
      _phase = _Phase.result;
      _stars = stars;
      _saving = true;
    });
    unawaited(Musica.instance.volverAlFondo());
    unawaited(Sonidos.instance.resultado(stars));
    final app = AppScope.of(context);
    final before = app.level.level;
    final m = widget.secreta;
    final data = m == null
        ? await app.completeStop(
            _playId!,
            widget.globalIndex,
            stars,
            pruebas: _pruebas,
          )
        : await _completarSecreta(app, m, stars);
    if (!mounted) return;
    setState(() {
      _reward = data;
      // Si el servidor sacó otra nota, la suya es la que vale.
      _stars = ((data?['stars'] as num?)?.toInt() ?? stars).clamp(0, 3);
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
            ? Interfaz.t(
                'stop_games.stop_game_screen.ganaste_un_accesorio_nuevo_miralo_en',
                '¡Ganaste un accesorio nuevo! Míralo en el Armario.',
              )
            : Interfaz.f(
                'stop_games.stop_game_screen.ganaste_accesorios_miralos_en_el_armario',
                '¡Ganaste {1} accesorios! Míralos en el Armario.',
                [won],
              ),
        icon: const Icon(Icons.card_giftcard_rounded, color: Color(0xFFB4541E)),
        duration: const Duration(seconds: 5),
      );
    }
    final after = app.level.level;
    if (data != null && after > before) await showLevelUp(context, after);
  }

  /// Premio de la misión secreta (sin estrellas no se cobra).
  Future<Map<String, dynamic>?> _completarSecreta(
    AppState app,
    MisionSecreta m,
    int stars,
  ) async {
    if (stars < 1) return const {};
    final r = await EventosServidor.instancia.completarMision(
      app.client,
      m.id,
      stars,
    );
    if (r == null) return null;
    if (r['ok'] == true) app.applyTotals(r);
    return {...r, 'first_time': r['ok'] == true};
  }

  int _level(AppScopeData s) => gameLevel(s.ageGroup);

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
          title: Interfaz.t(
            'stop_games.stop_game_screen.salir_de_la_parada',
            '¿Salir de la parada?',
          ),
          message: Interfaz.t(
            'stop_games.stop_game_screen.si_sales_ahora_no_se_guarda',
            'Si sales ahora no se guarda el avance de esta parada.',
          ),
          confirmLabel: Interfaz.t(
            'stop_games.stop_game_screen.salir',
            'Salir',
          ),
          confirmColor: PlayfulColors.red,
          cancelLabel: Interfaz.t(
            'stop_games.stop_game_screen.seguir_jugando',
            'Seguir jugando',
          ),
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
                  title: widget.secreta != null
                      ? Interfaz.t(
                          'stop_games.stop_game_screen.mision_secreta',
                          'Misión secreta',
                        )
                      : (_isFinal
                            ? Interfaz.t(
                                'stop_games.stop_game_screen.desafio_final',
                                'Desafío final',
                              )
                            : widget.zone.name),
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

/// Datos del jugador que usan los juegos.
class AppScopeData {
  const AppScopeData(this.ageGroup, this.characterId);

  final AgeGroup ageGroup;
  final String characterId;
}
