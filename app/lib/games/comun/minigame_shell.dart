import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_dialog.dart';
import '../../core/ui/lamp_toast.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/economy_icons.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/rewards.dart';
import '../../features/mascot/mascot_avatar.dart';
import 'game_common.dart';
import 'game_kit.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/mascot/reacciones.dart';
import '../../core/sound/sonidos.dart';
import '../../core/sound/musica.dart';
import '../../core/app_state.dart';
import '../../core/servidor/etiqueta_evento.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/premios/premio.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../../core/ui/numeros.dart';
import '../../features/ranking_juego/ranking_juego_screen.dart';
import 'marcador.dart';

part 'partes/puntaje.dart';
part 'partes/tarjeta.dart';

enum _Stage { ready, starting, playing, result }

/// Datos de una partida de un minijuego con niveles.
class GameRun {
  GameRun({
    required this.level,
    required this.upgrades,
    required this.finish,
    this.lampara = false,
  });

  /// El servidor sorteó una lamparita para esta partida. Los juegos que la
  /// muestran adentro (honda, rebaño) la esconden y avisan si la atrapó;
  /// en los demás aparece al final.
  final bool lampara;

  /// Nivel en el que empieza (guardado en el servidor).
  final int level;

  /// Mejoras compradas (mejora → escalón).
  final Map<String, int> upgrades;

  /// Termina la partida: estrellas, nivel alcanzado, lo juntado y las
  /// cuentas de la partida (ver [RunFinished]).
  final RunFinished finish;
}

/// Marco de los minijuegos del inicio: empezar gasta una Lámpara, se juega
/// y al final el servidor da unos pocos Pasos (con tope por día).
class MinigameShell extends StatefulWidget {
  const MinigameShell({
    super.key,
    required this.title,
    required this.description,
    this.builder,
    this.gameId,
    this.claveAyuda,
    this.runBuilder,
    this.shop,
    this.portada,
  });

  /// Dibujo de la tarjeta del juego (en assets/juegos): va en el ranking.
  final String? portada;

  /// Juego con niveles: id en el servidor y su constructor.
  final String? gameId;

  /// Ayuda de primera vez (guias.json); sin ella se usa `juego:<gameId>`.
  final String? claveAyuda;
  final Widget Function(BuildContext context, GameRun run)? runBuilder;

  /// Tienda de mejoras para mostrar antes de jugar.
  final Widget? shop;

  final String title;

  /// Qué hay que hacer (se muestra antes de empezar).
  final String description;

  /// Arma el juego; llama a `onFinish` con las estrellas.
  final Widget Function(BuildContext context, GameFinished onFinish)? builder;

  @override
  State<MinigameShell> createState() => _MinigameShellState();
}

/// Juegos que esconden la lamparita adentro (hay que atraparla).
const _juegosConLampara = {'honda', 'rebano'};

class _MinigameShellState extends State<MinigameShell> {
  _Stage _stage = _Stage.ready;
  int? _playId;
  bool _lampara = false;
  int _round = 0;
  int _stars = 0;
  Map<String, dynamic>? _reward;
  bool _saving = false;

  /// Puntaje de la última partida y mi récord en este juego.
  int _puntos = 0;
  int _record = 0;
  bool _nuevoRecord = false;

  @override
  void initState() {
    super.initState();
    unawaited(_leerRecord());
  }

  @override
  void dispose() {
    // Si se sale en medio de la partida, el marcador queda libre.
    Marcador.instancia.soltar();
    super.dispose();
  }

  Future<void> _leerRecord() async {
    final uid = AppScope.of(context).auth.currentUser?.id;
    final juego = widget.gameId;
    if (uid == null || juego == null) return;
    final r = await RecordLocal.de(uid, juego);
    if (mounted) setState(() => _record = r);
  }

  Future<void> _start() async {
    setState(() => _stage = _Stage.starting);
    final play = await AppScope.of(context).startPlay('minijuego');
    if (!mounted) return;
    if (play.playId == null) {
      setState(() => _stage = _Stage.ready);
      showPlayError(context, play.error!);
      return;
    }
    // ¿Aparece una lamparita en esta partida? Lo decide el servidor.
    final lampara = await AppScope.of(context).sortearLampara(play.playId!);
    if (!mounted) return;
    // Cuenta puntos desde ya (solo los juegos con niveles; lo que vale cada
    // cosa sale del servidor).
    final juego = widget.gameId;
    if (juego != null && widget.runBuilder != null) {
      Marcador.instancia.empezar(
        juego,
        AppScope.of(context).config.pesosDe(juego),
      );
    }
    setState(() {
      _playId = play.playId;
      _lampara = lampara;
      _round++;
      _stage = _Stage.playing;
    });
    unawaited(Musica.instance.entrar(widget.gameId ?? 'fondo'));
  }

  Future<void> _finishedRun(
    int stars, {
    required int level,
    int espigas = 0,
    int talentos = 0,
    int lamps = 0,
    Map<String, int> datos = const {},
  }) async {
    final marca = Marcador.instancia.cerrar();
    setState(() {
      _stars = stars;
      _stage = _Stage.result;
      _saving = true;
      _reward = null;
      _puntos = marca.puntos;
      _nuevoRecord = false;
    });
    unawaited(Musica.instance.volverAlFondo());
    unawaited(Sonidos.instance.resultado(stars));
    final app = AppScope.of(context);
    final before = app.level.level;
    // Las cuentas de la partida van antes del cierre: así el servidor ya las
    // tiene cuando revisa los logros de hazaña. Las estrellas van siempre:
    // un reto puede pedir «con 3 estrellas».
    await app.partidaDatos(_playId!, {...datos, 'estrellas': stars});
    final data = await app.finishMinigame2(
      _playId!,
      stars,
      game: widget.gameId!,
      level: level,
      espigas: espigas,
      talentos: talentos,
      // Los juegos sin lamparita adentro la reciben igual al final.
      lamps: _juegosConLampara.contains(widget.gameId)
          ? lamps
          : (_lampara ? 1 : 0),
      conteo: marca.conteo,
    );
    if (!mounted) return;
    await _anotarRecord(data?['puntaje'], marca.puntos);
    if (!mounted) return;
    setState(() {
      _reward = data;
      _saving = false;
    });
    if (((data?['lamps_awarded'] as num?) ?? 0) > 0) {
      unawaited(Sonidos.instance.tocar('lampara'));
    }
    if (app.level.level > before) await showLevelUp(context, app.level.level);
    // Si con esta partida cumplió un reto, el servidor lo paga y se festeja.
    if (mounted) await revisarRetos(context);
  }

  Future<void> _finished(int stars) async {
    setState(() {
      _stars = stars;
      _stage = _Stage.result;
      _saving = true;
      _reward = null;
    });
    unawaited(Musica.instance.volverAlFondo());
    unawaited(Sonidos.instance.resultado(stars));
    final app = AppScope.of(context);
    final before = app.level.level;
    final data = await app.finishMinigame(_playId!, stars);
    if (!mounted) return;
    setState(() {
      _reward = data;
      _saving = false;
    });
    if (((data?['lamps_awarded'] as num?) ?? 0) > 0) {
      unawaited(Sonidos.instance.tocar('lampara'));
    }
    if (app.level.level > before) await showLevelUp(context, app.level.level);
    // Si con esta partida cumplió un reto, el servidor lo paga y se festeja.
    if (mounted) await revisarRetos(context);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final characterId = app.mascot?.characterId ?? 'ovejita';
    final playful = AppStyleData.of(context).isPlayful;
    return AyudaAlEntrar(
      clave:
          widget.claveAyuda ??
          (widget.gameId == null ? null : 'juego:${widget.gameId}'),
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: widget.title,
                  trailing: widget.gameId == null
                      ? null
                      : EtiquetaEvento(juego: widget.gameId!, tamano: 36),
                ),
                Expanded(
                  child: switch (_stage) {
                    _Stage.playing => KeyedSubtree(
                      key: ValueKey(_round),
                      child: widget.runBuilder != null
                          ? Column(
                              children: [
                                // Puntos y tiempo de la partida.
                                const BarraMarcador(),
                                Expanded(
                                  child: widget.runBuilder!(
                                    context,
                                    GameRun(
                                      level: app.minigameLevel(widget.gameId!),
                                      upgrades: app.minigameUpgrades(
                                        widget.gameId!,
                                      ),
                                      finish: _finishedRun,
                                      lampara: _lampara,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : widget.builder!(context, _finished),
                    ),
                    _Stage.ready || _Stage.starting => LayoutBuilder(
                      builder: (context, box) => ListView(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                        children: [
                          _Card(
                            playful: playful,
                            child: Text(
                              widget.description,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 19,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          Center(
                            child: MascotAvatar(
                              characterId: characterId,
                              mood: MascotMood.playing,
                              size: box.maxWidth * 0.45,
                            ),
                          ),
                          if (widget.gameId != null)
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: GamePill(
                                  text: Interfaz.f(
                                    'comun.minigame_shell.nivel',
                                    'Nivel {1}',
                                    [app.minigameLevel(widget.gameId!)],
                                  ),
                                ),
                              ),
                            ),
                          if (widget.shop != null) widget.shop!,
                          Center(
                            child: GamePill(
                              text: Interfaz.t(
                                'comun.minigame_shell.usa_1',
                                'Usa 1',
                              ),
                              trailing: LamparaIcon(size: 22),
                            ),
                          ),
                          const SizedBox(height: 8),
                          AppButton(
                            id: 'comun.minigame_shell.boton',
                            label: _stage == _Stage.starting
                                ? 'Encendiendo…'
                                : Interfaz.t(
                                    'comun.minigame_shell.jugar',
                                    '¡Jugar!',
                                  ),
                            color: PlayfulColors.green,
                            icon: const Icon(Icons.play_arrow_rounded),
                            onPressed: _stage == _Stage.starting
                                ? null
                                : _start,
                          ),
                          if (widget.gameId != null &&
                              widget.runBuilder != null) ...[
                            const SizedBox(height: 10),
                            _BotonRanking(
                              juego: widget.gameId!,
                              nombre: widget.title,
                              portada: widget.portada,
                              record: _record,
                            ),
                          ],
                        ],
                      ),
                    ),
                    _Stage.result => LayoutBuilder(
                      builder: (context, box) => ListView(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                        children: [
                          Center(
                            child: MascotAvatar(
                              characterId: characterId,
                              mood: Reacciones.porEstrellas(_stars),
                              size: box.maxWidth * 0.42,
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < 3; i++)
                                Icon(
                                  i < _stars
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  size: 56,
                                  color: const Color(0xFFFFC93C),
                                ),
                            ],
                          ),
                          if (widget.runBuilder != null)
                            _PuntajeResultado(
                              puntos: _puntos,
                              record: _record,
                              nuevo: _nuevoRecord,
                            ),
                          const SizedBox(height: 8),
                          _Card(
                            playful: playful,
                            child: _saving
                                ? const Center(
                                    child: CircularProgressIndicator(),
                                  )
                                : Column(
                                    children: [
                                      Text(
                                        _stars >= 2
                                            ? Interfaz.t(
                                                'comun.minigame_shell.muy_bien',
                                                '¡Muy bien!',
                                              )
                                            : Interfaz.t(
                                                'comun.minigame_shell.buen_intento',
                                                '¡Buen intento!',
                                              ),
                                        style: TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      if (_reward?['level'] != null)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 6,
                                          ),
                                          child: GamePill(
                                            text: Interfaz.f(
                                              'comun.minigame_shell.ahora_vas_en_el_nivel',
                                              'Ahora vas en el nivel {1}',
                                              [_reward!['level']],
                                            ),
                                          ),
                                        ),
                                      if (_reward?['pending'] == true)
                                        const PremioPendienteAviso()
                                      else
                                        RewardRow(
                                          steps:
                                              (_reward?['steps_awarded']
                                                      as num?)
                                                  ?.toInt() ??
                                              0,
                                          espigas:
                                              (_reward?['espigas_awarded']
                                                      as num?)
                                                  ?.toInt() ??
                                              0,
                                          talentos:
                                              (_reward?['talentos_awarded']
                                                      as num?)
                                                  ?.toInt() ??
                                              0,
                                          lamps:
                                              (_reward?['lamps_awarded']
                                                      as num?)
                                                  ?.toInt() ??
                                              0,
                                          alignment: MainAxisAlignment.center,
                                          size: 22,
                                        ),
                                    ],
                                  ),
                          ),
                          const SizedBox(height: 18),
                          AppButton(
                            id: 'comun.minigame_shell.jugar_otra_vez',
                            label: Interfaz.t(
                              'comun.minigame_shell.jugar_otra_vez_2',
                              'Jugar otra vez',
                            ),
                            color: PlayfulColors.green,
                            onPressed: _saving ? null : _start,
                          ),
                          const SizedBox(height: 10),
                          AppButton(
                            id: 'comun.minigame_shell.volver',
                            label: Interfaz.t(
                              'comun.minigame_shell.volver_2',
                              'Volver',
                            ),
                            compact: true,
                            color: PlayfulColors.blue,
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                        ],
                      ),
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
