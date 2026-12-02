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
    final play = await AppScope.of(context).startPlay('girar');
    if (!mounted) return;
    if (play.playId == null) {
      showPlayError(context, play.error!);
      return;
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
                MaterialPageRoute(
                  builder: (_) => PictureQuestionPage(color: cat.color),
                ),
              )
              .then((ok) => ok == null ? null : _QuestionResult(ok, 0, 0))
        : await Navigator.of(context).push<_QuestionResult>(
            MaterialPageRoute(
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
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              const GameTopBar(title: '¡A girar!'),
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
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu({required this.onSolo});

  final VoidCallback onSolo;

  Future<void> _desafiar(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const ElegirAmigoScreen(juego: JuegoDesafio.girar),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: const EdgeInsets.fromLTRB(28, 8, 28, 28),
        children: [
          Center(
            child: RouletteWheel(
              angle: 0.3,
              done: const {},
              size: math.min(box.maxWidth * 0.75, 300),
            ),
          ),
          const SizedBox(height: 12),
          const SceneText(
            'Gira la rueda, responde y gana las 5 categorías.\n¡Tienes 3 corazones!',
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
          const SizedBox(height: 24),
          AppButton(
            label: 'Jugar solo',
            color: PlayfulColors.green,
            icon: const Icon(Icons.person_rounded),
            onPressed: onSolo,
          ),
          // Los de 3 a 6 años juegan con dibujos: el desafío es de lectura.
          if (AppScope.of(context).ageGroup.readsText) ...[
            const SizedBox(height: 14),
            AppButton(
              label: 'Desafiar a un amigo',
              color: PlayfulColors.blue,
              icon: const Icon(Icons.people_alt_rounded),
              onPressed: () => _desafiar(context),
            ),
            const DesafiosPanel(juego: JuegoDesafio.girar),
          ],
        ],
      ),
    );
  }
}

class _Game extends StatelessWidget {
  const _Game({
    required this.angle,
    required this.won,
    required this.lives,
    required this.category,
    required this.canSpin,
    required this.onSpin,
  });

  final double angle;
  final Set<String> won;
  final int lives;
  final RouletteCategory? category;
  final bool canSpin;
  final VoidCallback onSpin;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          // Vidas y categorías ganadas, sobre tarjeta blanca.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: playful ? PlayfulColors.outline : AppColors.goldSoft,
                width: playful ? 3 : 1,
              ),
            ),
            child: Row(
              children: [
                for (var i = 0; i < _RouletteScreenState.maxLives; i++)
                  Icon(
                    i < lives
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: PlayfulColors.red,
                    size: 26,
                  ),
                const Spacer(),
                for (final c in RouletteCategory.all)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: CircleAvatar(
                      radius: 15,
                      backgroundColor: won.contains(c.id)
                          ? c.color
                          : const Color(0xFFE6E1D6),
                      child: Icon(
                        won.contains(c.id)
                            ? Icons.emoji_events_rounded
                            : c.icon,
                        size: 16,
                        color: won.contains(c.id)
                            ? Colors.white
                            : const Color(0xFF8F897C),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: RouletteWheel(
              angle: angle,
              done: won,
              size: math.min(box.maxWidth * 0.85, 330),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 34,
            child: category == null
                ? const SizedBox()
                : SceneText(canSpin ? '' : category!.name, fontSize: 26),
          ),
          const SizedBox(height: 12),
          AppButton(
            label: canSpin ? '¡GIRAR!' : 'Girando...',
            color: PlayfulColors.yellow,
            onPressed: canSpin ? onSpin : null,
          ),
        ],
      ),
    );
  }
}

class _QuestionResult {
  const _QuestionResult(this.correct, this.steps, this.espigas);

  final bool correct;
  final int steps;
  final int espigas;
}

/// Pregunta de la categoría que salió.
class _QuestionPage extends StatefulWidget {
  const _QuestionPage({required this.category, required this.alreadyWon});

  final RouletteCategory category;
  final bool alreadyWon;

  @override
  State<_QuestionPage> createState() => _QuestionPageState();
}

class _QuestionPageState extends State<_QuestionPage> {
  TriviaRepository? _repo;
  TriviaQuestion? _question;
  TriviaAnswer? _answer;
  int? _chosen;
  bool _error = false;
  String _errorText = 'No pude traer la pregunta.';
  bool _sending = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_repo == null) {
      _repo = TriviaRepository(AppScope.of(context).client);
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _error = false);
    try {
      final q = await _repo!.fetchQuestion(widget.category.id);
      if (!mounted) return;
      setState(() {
        _question = q;
        _error = q == null;
        _errorText = q == null
            ? 'Ya respondiste todas las preguntas de esta categoría esta semana. '
                  '¡Gira de nuevo!'
            : _errorText;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = true;
          _errorText = 'No pude traer la pregunta.';
        });
      }
    }
  }

  Future<void> _choose(int i) async {
    if (_answer != null || _sending) return;
    setState(() {
      _chosen = i;
      _sending = true;
    });
    try {
      final a = await _repo!.answer(_question!.id, i);
      if (!mounted) return;
      final newLevel = AppScope.of(context).applyTotals(a.totals);
      setState(() {
        _answer = a;
        _sending = false;
      });
      if (newLevel != null) await showLevelUp(context, newLevel);
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      showGameToast(context, 'No hay conexión. Intenta de nuevo.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cat = widget.category;
    final q = _question;
    final a = _answer;
    final characterId = AppScope.of(context).mascot?.characterId ?? 'ovejita';
    return PopScope(
      canPop: a != null || _error,
      onPopInvokedWithResult: (didPop, _) {},
      child: Scaffold(
        backgroundColor: cat.color,
        body: SafeArea(
          child: _error
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SceneText(
                          _errorText,
                          fontSize: 20,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        AppButton(
                          label: 'Reintentar',
                          color: PlayfulColors.green,
                          onPressed: _load,
                        ),
                        const SizedBox(height: 10),
                        AppButton(
                          label: 'Volver',
                          compact: true,
                          color: PlayfulColors.blue,
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                )
              : q == null
              ? const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  children: [
                    Row(
                      children: [
                        Icon(cat.icon, color: Colors.white, size: 30),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SceneText(
                            cat.name,
                            fontSize: 24,
                            textAlign: TextAlign.start,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: MascotAvatar(
                        characterId: characterId,
                        mood: a == null
                            ? MascotMood.thinking
                            : (a.correct
                                  ? MascotMood.celebrating
                                  : MascotMood.wrongAnswer),
                        size: 130,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: PlayfulColors.outline,
                          width: 3,
                        ),
                      ),
                      child: Text(
                        q.question,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (var i = 0; i < q.options.length; i++) ...[
                      _Option(
                        text: q.options[i],
                        letter: String.fromCharCode(65 + i),
                        state: a == null
                            ? (_chosen == i
                                  ? _OptState.chosen
                                  : _OptState.normal)
                            : i == a.correctIndex
                            ? _OptState.correct
                            : (_chosen == i
                                  ? _OptState.wrong
                                  : _OptState.dimmed),
                        onTap: () => _choose(i),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (a != null) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.correct
                                  ? (widget.alreadyWon
                                        ? '¡Bien! (ya tenías esta categoría)'
                                        : '¡Ganaste ${cat.name}!')
                                  : '¡Casi! Pierdes un corazón.',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: a.correct
                                    ? const Color(0xFF2E7D32)
                                    : const Color(0xFFC62828),
                              ),
                            ),
                            if (a.explanation != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                a.explanation!,
                                style: const TextStyle(
                                  fontSize: 16,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                            if (a.reference != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                a.reference!,
                                style: const TextStyle(
                                  fontStyle: FontStyle.italic,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            RewardRow(
                              steps: a.stepsAwarded,
                              espigas: a.espigasAwarded,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      AppButton(
                        label: 'Seguir',
                        color: PlayfulColors.yellow,
                        onPressed: () => Navigator.pop(
                          context,
                          _QuestionResult(
                            a.correct,
                            a.stepsAwarded,
                            a.espigasAwarded,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

enum _OptState { normal, chosen, correct, wrong, dimmed }

class _Option extends StatelessWidget {
  const _Option({
    required this.text,
    required this.letter,
    required this.state,
    required this.onTap,
  });

  final String text;
  final String letter;
  final _OptState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Fondo claro con texto oscuro, o color fuerte con texto blanco.
    final (Color bg, Color fg) = switch (state) {
      _OptState.correct => (const Color(0xFF2E7D32), Colors.white),
      _OptState.wrong => (const Color(0xFFC62828), Colors.white),
      _OptState.chosen => (const Color(0xFFFFF3C4), AppColors.textPrimary),
      _OptState.dimmed => (const Color(0xFFF1EEE8), AppColors.textSecondary),
      _OptState.normal => (Colors.white, AppColors.textPrimary),
    };
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: PlayfulColors.outline, width: 2.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Text(
                letter,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: fg,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
              if (state == _OptState.correct)
                const Icon(Icons.check_circle, color: Colors.white),
              if (state == _OptState.wrong)
                const Icon(Icons.cancel, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

class _Finished extends StatelessWidget {
  const _Finished({
    required this.won,
    required this.categories,
    required this.steps,
    required this.espigas,
    required this.onAgain,
  });

  final bool won;
  final int categories;
  final int steps;
  final int espigas;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final characterId = AppScope.of(context).mascot?.characterId ?? 'ovejita';
    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 16, 28, 28),
      children: [
        Center(
          child: MascotAvatar(
            characterId: characterId,
            mood: Reacciones.porEstrellas(won ? 3 : 0),
            size: 190,
          ),
        ),
        SceneText(
          won ? '¡Ganaste las 5 categorías!' : 'Se acabaron los corazones',
          fontSize: 28,
        ),
        const SizedBox(height: 6),
        SceneText(
          '$categories de ${RouletteCategory.all.length} categorías',
          fontSize: 20,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: RewardRow(
            steps: steps,
            espigas: espigas,
            alignment: MainAxisAlignment.center,
            size: 22,
          ),
        ),
        const SizedBox(height: 22),
        AppButton(
          label: 'Jugar otra vez',
          color: PlayfulColors.green,
          onPressed: onAgain,
        ),
        const SizedBox(height: 12),
        AppButton(
          label: 'Volver',
          compact: true,
          color: PlayfulColors.blue,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}
