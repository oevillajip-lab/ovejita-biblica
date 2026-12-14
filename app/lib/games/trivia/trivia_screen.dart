import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/premios/premio.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/economy_icons.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/texto_que_se_desliza.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/scene_text.dart';
import '../../features/mascot/mascot_avatar.dart';
import 'trivia_repository.dart';
import '../../features/desafio/desafio_repository.dart';
import '../../features/desafio/desafios_panel.dart';
import '../../features/desafio/elegir_amigo_screen.dart';
import '../../core/mascot/reacciones.dart';
import '../../core/sound/sonidos.dart';
import '../../core/sound/musica.dart';
import '../../core/sound/vibrar.dart';
import '../../core/errores/errores.dart';
import '../../core/app_state.dart';
import '../../core/servidor/etiqueta_evento.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/ui/boton_leer.dart';
import '../../core/sound/voz.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/offline/preguntas_guardadas.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import 'pregunta_larga.dart';
import '../../core/ui/icono_juego.dart';

part 'widgets/pantallas.dart';
part 'widgets/pregunta.dart';

/// Colores de las 4 respuestas (sin verde ni rojo, que indican acierto y error).
const _answerColors = [
  PlayfulColors.blue,
  PlayfulColors.orange,
  PlayfulColors.purple,
  PlayfulColors.yellow,
];

enum _Phase { menu, loading, error, asking, sending, answered, finished }

/// Pantalla de la trivia: el personaje hace la pregunta en un globo, hay
/// barra de progreso, reloj (más largo para niños) y 2 a 4 respuestas.
/// Cada ronda gasta una Lámpara.
class TriviaScreen extends StatefulWidget {
  const TriviaScreen({super.key, this.roundSize = 5, this.adultSeconds = 20});

  final int roundSize;

  /// Segundos por pregunta para jóvenes y adultos (los niños tienen 15 más).
  final int adultSeconds;

  @override
  State<TriviaScreen> createState() => _TriviaScreenState();
}

class _TriviaScreenState extends State<TriviaScreen> {
  TriviaRepository? _repo;
  _Phase _phase = _Phase.menu;
  List<TriviaQuestion> _questions = const [];
  int _index = 0;
  int? _chosen;
  TriviaAnswer? _answer;
  int _correctCount = 0;

  /// La partida abierta: al terminar se le mandan los aciertos y los errores,
  /// que es con lo que el servidor arma los logros de hazaña («sin errar
  /// ninguna») sin compilar.
  int? _playId;
  int _stepsEarned = 0;
  int _levelAtStart = 1;
  int _levelNow = 1;
  Timer? _timer;
  int _secondsLeft = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_repo == null) {
      final app = AppScope.of(context);
      _repo = TriviaRepository(
        app.client,
        alAnotar: app.anotarRespuestaSinConexion,
        sinConexion: () => app.offline,
      );
      unawaited(Musica.instance.entrar('trivia'));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(Musica.instance.volverAlFondo());
    super.dispose();
  }

  /// Los niños tienen más tiempo para leer.
  int get _seconds => AppScope.of(context).ageGroup.isKid
      ? widget.adultSeconds + 15
      : widget.adultSeconds;

  String _errorText = Interfaz.t(
    'trivia.trivia_screen.no_pude_traer_las_preguntas_revisa',
    'No pude traer las preguntas. Revisa tu conexión.',
  );

  Future<void> _load() async {
    setState(() {
      _phase = _Phase.loading;
      _index = 0;
      _correctCount = 0;
      _stepsEarned = 0;
      _levelAtStart = AppScope.of(context).level.level;
      _levelNow = _levelAtStart;
    });
    final app = AppScope.of(context);
    // Sin internet y sin preguntas nuevas: modo repaso. Sin premios para lo
    // repasado (lo decide el servidor), se entra sin Lámpara y se avisa.
    final guardadas = PreguntasGuardadas.instancia;
    await guardadas.cargar();
    if (!mounted) return;
    // Sin nuevas y sin repaso: pide internet, sin gastar Lámpara.
    if (app.offline && guardadas.sinNada) {
      setState(() {
        _errorText = textoSinPreguntasGuardadas();
        _phase = _Phase.error;
      });
      return;
    }
    if (app.offline && guardadas.repasoSinPremios) {
      await avisarModoRepaso(context);
      if (!mounted) return;
      _playId = null;
      await _cargarRonda();
      return;
    }
    final play = await app.startPlay('trivia');
    if (!mounted) return;
    if (play.playId == null) {
      setState(() {
        _errorText = play.error!;
        _phase = _Phase.error;
      });
      return;
    }
    _playId = play.playId;
    await _cargarRonda();
  }

  Future<void> _cargarRonda() async {
    try {
      final round = await _repo!.fetchRound(size: widget.roundSize);
      if (!mounted) return;
      if (round.isEmpty) {
        setState(() {
          _errorText = Interfaz.t(
            'trivia.trivia_screen.respondiste_todas_las_preguntas_de_esta',
            '¡Respondiste todas las preguntas de esta semana! Vuelve en unos días para preguntas que no viste.',
          );
          _phase = _Phase.error;
        });
        return;
      }
      _questions = round;
      _startQuestion();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'trivia_screen.load');
      if (mounted) {
        setState(() {
          _errorText = PreguntasGuardadas.instancia.cantidad == 0
              ? textoSinPreguntasGuardadas()
              : Interfaz.t(
                  'trivia.trivia_screen.no_pude_traer_las_preguntas_revisa_2',
                  'No pude traer las preguntas. Revisa tu conexión.',
                );
          _phase = _Phase.error;
        });
      }
    }
  }

  void _startQuestion() {
    _timer?.cancel();
    setState(() {
      _phase = _Phase.asking;
      _chosen = null;
      _answer = null;
      _secondsLeft = _seconds;
    });
    if (_seconds > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted || _phase != _Phase.asking) return t.cancel();
        if (_secondsLeft <= 1) {
          t.cancel();
          _choose(TriviaRepository.timeoutChoice);
        } else {
          setState(() => _secondsLeft--);
        }
      });
    }
  }

  Future<void> _choose(int choice) async {
    // Ya eligió (o se acabó el tiempo): la ovejita deja de leer.
    unawaited(Voz.instancia.callar());
    if (_phase != _Phase.asking) return;
    _timer?.cancel();
    setState(() {
      _phase = _Phase.sending;
      _chosen = choice;
    });
    try {
      final result = await _repo!.answer(_questions[_index].id, choice);
      if (!mounted) return;
      final app = AppScope.of(context);
      app.applyTotals(result.totals);
      unawaited(Sonidos.instance.tocar(result.correct ? 'acierto' : 'error'));
      if (!result.correct) Vibrar.suave();
      setState(() {
        _answer = result;
        _phase = _Phase.answered;
        if (result.correct) _correctCount++;
        _stepsEarned += result.stepsAwarded;
        _levelNow = app.level.level;
      });
      if (result.aviso case final aviso?) showGameToast(context, aviso);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'trivia_screen.choose');
      if (!mounted) return;
      // Se cortó internet en medio: sigue con preguntas del teléfono.
      if (fallo is SinConexionTrivia) {
        final resto = await _repo!.preguntasDelTelefono(
          _questions.length - _index,
        );
        if (!mounted) return;
        if (resto.isNotEmpty) {
          _questions = [..._questions.sublist(0, _index), ...resto];
          showGameToast(context, textoSeguimosSinConexion());
          _startQuestion();
          return;
        }
        showGameToast(context, textoSinPreguntasGuardadas());
      } else {
        showGameToast(
          context,
          Interfaz.t(
            'trivia.trivia_screen.no_hay_conexion_intenta_de_n',
            'No hay conexión. Intenta de nuevo.',
          ),
        );
      }
      setState(() => _phase = _Phase.asking);
    }
  }

  /// Manda las cuentas de la trivia y, ya guardadas, revisa los retos: si
  /// con esta cumplió uno, el servidor lo paga y se festeja.
  Future<void> _datosYRetos(int id) async {
    await AppScope.of(context).partidaDatos(id, {
      'aciertos': _correctCount,
      'errores': _questions.length - _correctCount,
    });
    if (mounted) await revisarRetos(context);
  }

  void _next() {
    if (_index + 1 >= _questions.length) {
      final id = _playId;
      if (id != null) unawaited(_datosYRetos(id));
      setState(() => _phase = _Phase.finished);
    } else {
      _index++;
      _startQuestion();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AyudaAlEntrar(
      clave: 'juego:trivia',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t(
                    'trivia.trivia_screen.trivia_biblica',
                    'Trivia bíblica',
                  ),
                  trailing: EtiquetaEvento(juego: 'trivia', tamano: 36),
                ),
                Expanded(child: _body(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final state = AppScope.of(context);
    final characterId = state.mascot?.characterId ?? 'ovejita';
    switch (_phase) {
      case _Phase.menu:
        return _Menu(
          characterId: characterId,
          onSolo: _load,
          onDesafiar: () => Navigator.of(context).push(
            RutaServidor<void>(
              builder: (_) =>
                  const ElegirAmigoScreen(juego: JuegoDesafio.trivia),
            ),
          ),
        );
      case _Phase.loading:
        return const Center(child: CircularProgressIndicator());
      case _Phase.error:
        return _Message(
          characterId: characterId,
          mood: MascotMood.sad,
          text: _errorText,
          primary: (
            Interfaz.t('trivia.trivia_screen.reintentar', 'Reintentar'),
            _load,
          ),
        );
      case _Phase.finished:
        return _Results(
          characterId: characterId,
          correct: _correctCount,
          total: _questions.length,
          steps: _stepsEarned,
          newLevel: _levelNow > _levelAtStart ? _levelNow : null,
          levelName: state.levelName,
          stepsName: state.config.economy.steps,
          onAgain: _load,
        );
      case _Phase.asking:
      case _Phase.sending:
      case _Phase.answered:
        return _QuestionView(
          characterId: characterId,
          question: _questions[_index],
          number: _index + 1,
          total: _questions.length,
          seconds: _seconds,
          secondsLeft: _secondsLeft,
          chosen: _chosen,
          answer: _answer,
          sending: _phase == _Phase.sending,
          currency: state.config.economy.steps,
          onChoose: _choose,
          onNext: _next,
          isLast: _index + 1 >= _questions.length,
        );
    }
  }
}
