import 'dart:async';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/ui/lamp_toast.dart';
import '../../core/ui/game_dialog.dart';

import '../../core/app_scope.dart';
import '../desafio/desafio_repository.dart';
import '../desafio/desafios_panel.dart';
import '../desafio/elegir_amigo_screen.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/rewards.dart';
import '../../core/ui/scene_text.dart';
import '../../games/trivia/trivia_repository.dart';
import '../mascot/mascot_avatar.dart';
import '../../core/profile/age_group.dart';
import 'picture_question.dart';
import 'roulette_category.dart';
import 'roulette_wheel.dart';
import '../../core/mascot/reacciones.dart';
import '../../core/sound/musica.dart';
import '../../core/sound/vibrar.dart';
import '../../core/errores/errores.dart';
import '../../core/app_state.dart';
import '../../core/servidor/etiqueta_evento.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/offline/preguntas_guardadas.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/ui/icono_juego.dart';

part 'widgets/pregunta.dart';
part 'widgets/ruleta.dart';

/// ¡A girar! (estilo Preguntados). Se gira, sale una categoría y se
/// responde una pregunta. Hay que ganar las 5 categorías antes de perder las
/// 3 vidas. Cada partida gasta una Lámpara. También se puede desafiar a un
/// amigo o a un rival al azar (modo desafío).
class RouletteScreen extends StatefulWidget {
  const RouletteScreen({super.key});

  @override
  State<RouletteScreen> createState() => _RouletteScreenState();
}

enum _Stage { menu, spinning, ready, question, finished }

class _RouletteScreenState extends State<RouletteScreen>
    with SingleTickerProviderStateMixin {
  static const maxLives = 3;

  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );
  Animation<double>? _spinAnim;
  double _angle = 0;
  final _random = math.Random();

  _Stage _stage = _Stage.menu;
  final Set<String> _won = {};
  int _lives = maxLives;
  int _steps = 0;
  int _espigas = 0;
  RouletteCategory? _category;

  @override
  void initState() {
    super.initState();
    unawaited(Musica.instance.entrar('girar'));
    _spin.addListener(
      () => setState(() => _angle = _spinAnim?.value ?? _angle),
    );
  }

  @override
  void dispose() {
    _spin.dispose();
    unawaited(Musica.instance.volverAlFondo());
    super.dispose();
  }

  Future<void> _start() async {
    final app = AppScope.of(context);
    // Sin internet y sin preguntas nuevas: modo repaso. Sin premios para lo
    // repasado (lo decide el servidor), se entra sin Lámpara y se avisa.
    // Sin repaso, pide internet sin gastar Lámpara.
    final guardadas = PreguntasGuardadas.instancia;
    await guardadas.cargar();
    if (!mounted) return;
    if (app.offline && guardadas.sinNada) {
      showGameToast(context, textoSinPreguntasGuardadas());
      return;
    }
    final repaso = app.offline && guardadas.repasoSinPremios;
    if (repaso) {
      await avisarModoRepaso(context);
      if (!mounted) return;
    } else {
      final play = await app.startPlay('girar');
      if (!mounted) return;
      if (play.playId == null) {
        showPlayError(context, play.error!);
        return;
      }
    }
    setState(() {
      _stage = _Stage.ready;
      _won.clear();
      _lives = maxLives;
      _steps = 0;
      _espigas = 0;
      _category = null;
    });
  }

  Future<void> _spinWheel() async {
    if (_stage != _Stage.ready) return;
    final turns = 4 + _random.nextInt(3);
    final end =
        _angle + turns * 2 * math.pi + _random.nextDouble() * 2 * math.pi;
    _spinAnim = Tween(
      begin: _angle,
      end: end,
    ).animate(CurvedAnimation(parent: _spin, curve: Curves.easeOutCubic));
    setState(() => _stage = _Stage.spinning);
    await _spin.forward(from: 0);
    if (!mounted) return;
    final cat = RouletteWheel.categoryAt(_angle);
    setState(() => _category = cat);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    await _ask(cat);
  }

  Future<void> _ask(RouletteCategory cat) async {
    setState(() => _stage = _Stage.question);
    final little = AppScope.of(context).ageGroup == AgeGroup.kids3to6;
    // Si todavía no llegaron los personajes, va la pregunta común.
    final pictures = little && await PictureQuestionPage.available();
    if (!mounted) return;
    final result = pictures
        ? await Navigator.of(context)
              .push<bool>(
                RutaServidor(
                  builder: (_) => PictureQuestionPage(color: cat.color),
                ),
              )
              .then((ok) => ok == null ? null : _QuestionResult(ok, 0, 0))
        : await Navigator.of(context).push<_QuestionResult>(
            RutaServidor(
              builder: (_) => _QuestionPage(
                category: cat,
                alreadyWon: _won.contains(cat.id),
              ),
            ),
          );
    if (!mounted) return;
    setState(() {
      if (result != null) {
        _steps += result.steps;
        _espigas += result.espigas;
        if (result.correct) {
          _won.add(cat.id);
        } else {
          Vibrar.suave();
          _lives--;
        }
      }
      final finished =
          _won.length == RouletteCategory.all.length || _lives <= 0;
      _stage = finished ? _Stage.finished : _Stage.ready;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AyudaAlEntrar(
      clave: 'juego:girar',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t(
                    'roulette.roulette_screen.a_girar',
                    '¡A girar!',
                  ),
                  trailing: EtiquetaEvento(juego: 'girar', tamano: 36),
                ),
                Expanded(
                  child: switch (_stage) {
                    _Stage.menu => _Menu(onSolo: _start),
                    _Stage.finished => _Finished(
                      won: _won.length == RouletteCategory.all.length,
                      categories: _won.length,
                      steps: _steps,
                      espigas: _espigas,
                      onAgain: _start,
                    ),
                    _ => _Game(
                      angle: _angle,
                      won: _won,
                      lives: _lives,
                      category: _category,
                      canSpin: _stage == _Stage.ready,
                      onSpin: _spinWheel,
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
