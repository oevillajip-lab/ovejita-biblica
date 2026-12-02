import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_dialog.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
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
  int _stepsEarned = 0;
  int _levelAtStart = 1;
  int _levelNow = 1;
  Timer? _timer;
  int _secondsLeft = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_repo == null) {
      _repo = TriviaRepository(AppScope.of(context).client);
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

  String _errorText = 'No pude traer las preguntas. Revisa tu conexión.';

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
    final play = await app.startPlay('trivia');
    if (!mounted) return;
    if (play.playId == null) {
      setState(() {
        _errorText = play.error!;
        _phase = _Phase.error;
      });
      return;
    }
    try {
      final round = await _repo!.fetchRound(size: widget.roundSize);
      if (!mounted) return;
      if (round.isEmpty) {
        setState(() {
          _errorText =
              '¡Respondiste todas las preguntas de esta semana! '
              'Vuelve en unos días para preguntas que no viste.';
          _phase = _Phase.error;
        });
        return;
      }
      _questions = round;
      _startQuestion();
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorText = 'No pude traer las preguntas. Revisa tu conexión.';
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
    } catch (_) {
      if (!mounted) return;
      showGameToast(context, 'No hay conexión. Intenta de nuevo.');
      setState(() => _phase = _Phase.asking);
    }
  }

  void _next() {
    if (_index + 1 >= _questions.length) {
      setState(() => _phase = _Phase.finished);
    } else {
      _index++;
      _startQuestion();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              const GameTopBar(title: 'Trivia bíblica'),
              Expanded(child: _body(context)),
            ],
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
            MaterialPageRoute<void>(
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
          primary: ('Reintentar', _load),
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

class _QuestionView extends StatelessWidget {
  const _QuestionView({
    required this.characterId,
    required this.question,
    required this.number,
    required this.total,
    required this.seconds,
    required this.secondsLeft,
    required this.chosen,
    required this.answer,
    required this.sending,
    required this.currency,
    required this.onChoose,
    required this.onNext,
    required this.isLast,
  });

  final String characterId;
  final TriviaQuestion question;
  final int number;
  final int total;
  final int seconds;
  final int secondsLeft;
  final int? chosen;
  final TriviaAnswer? answer;
  final bool sending;
  final String currency;
  final ValueChanged<int> onChoose;
  final VoidCallback onNext;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final answered = answer != null;
    final mood = !answered
        ? (sending ? MascotMood.thinking : MascotMood.idle)
        : (answer!.correct ? MascotMood.celebrating : MascotMood.wrongAnswer);

    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          _ProgressRow(
            number: number,
            total: total,
            seconds: seconds,
            secondsLeft: secondsLeft,
            answered: answered || sending,
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              MascotAvatar(
                characterId: characterId,
                mood: mood,
                talking: !answered && !sending,
                size: box.maxWidth * 0.3,
              ),
              const SizedBox(width: 8),
              Expanded(child: _Bubble(text: question.question)),
            ],
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < question.options.length; i++) ...[
            _OptionButton(
              label: question.options[i],
              letter: String.fromCharCode(65 + i),
              color: _answerColors[i % _answerColors.length],
              status: !answered
                  ? (chosen == i ? _OptionStatus.chosen : _OptionStatus.normal)
                  : i == answer!.correctIndex
                  ? _OptionStatus.correct
                  : (chosen == i ? _OptionStatus.wrong : _OptionStatus.dimmed),
              onTap: answered || sending ? null : () => onChoose(i),
            ),
            const SizedBox(height: 10),
          ],
          if (answered) ...[
            const SizedBox(height: 6),
            _Feedback(
              answer: answer!,
              timedOut: chosen == TriviaRepository.timeoutChoice,
              currency: currency,
              playful: playful,
            ),
            const SizedBox(height: 16),
            AppButton(
              label: isLast ? 'Ver resultado' : 'Siguiente',
              color: PlayfulColors.green,
              onPressed: onNext,
            ),
          ],
        ],
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({
    required this.number,
    required this.total,
    required this.seconds,
    required this.secondsLeft,
    required this.answered,
  });

  final int number;
  final int total;
  final int seconds;
  final int secondsLeft;
  final bool answered;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final border = playful ? PlayfulColors.outline : AppColors.goldSoft;
    final urgent = seconds > 0 && secondsLeft <= 5 && !answered;
    return Row(
      children: [
        SceneText('$number/$total', fontSize: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            height: playful ? 18 : 6,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border, width: playful ? 3 : 1),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: number / total,
                child: ColoredBox(
                  color: playful ? PlayfulColors.green : AppColors.gold,
                ),
              ),
            ),
          ),
        ),
        if (seconds > 0) ...[
          const SizedBox(width: 10),
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: playful
                  ? (urgent ? PlayfulColors.red : PlayfulColors.blue)
                  : Colors.white,
              border: Border.all(
                color: urgent && !playful ? PlayfulColors.red : border,
                width: playful ? 3 : 1.2,
              ),
            ),
            child: Text(
              '$secondsLeft',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 20,
                color: playful
                    ? Colors.white
                    : (urgent ? PlayfulColors.red : AppColors.textPrimary),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(22),
          topRight: Radius.circular(22),
          bottomRight: Radius.circular(22),
          bottomLeft: Radius.circular(4),
        ),
        border: Border.all(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: playful ? 20 : 18,
          height: 1.25,
          fontWeight: playful ? FontWeight.w600 : FontWeight.w500,
          color: playful ? PlayfulColors.outline : AppColors.textPrimary,
        ),
      ),
    );
  }
}

enum _OptionStatus { normal, chosen, correct, wrong, dimmed }

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.label,
    required this.letter,
    required this.color,
    required this.status,
    required this.onTap,
  });

  final String label;
  final String letter;
  final Color color;
  final _OptionStatus status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final mark = switch (status) {
      _OptionStatus.correct => const Icon(
        Icons.check_circle,
        color: Colors.white,
      ),
      _OptionStatus.wrong => const Icon(Icons.cancel, color: Colors.white),
      _ => null,
    };

    if (playful) {
      final bg = switch (status) {
        _OptionStatus.correct => PlayfulColors.green,
        _OptionStatus.wrong => PlayfulColors.red,
        _OptionStatus.dimmed => Color.lerp(color, Colors.white, 0.6)!,
        _ => color,
      };
      return Opacity(
        opacity: status == _OptionStatus.dimmed ? 0.7 : 1,
        child: AppButton(
          label: label,
          color: bg,
          compact: true,
          icon: mark ?? _LetterBadge(letter: letter),
          onPressed: onTap ?? () {},
        ),
      );
    }

    // Estilo minimalista: lista blanca con borde dorado fino.
    final (Color border, Color fill) = switch (status) {
      _OptionStatus.correct => (
        const Color(0xFF3E9B5A),
        const Color(0xFFEAF6EE),
      ),
      _OptionStatus.wrong => (PlayfulColors.red, const Color(0xFFFCECEB)),
      _OptionStatus.chosen => (AppColors.gold, const Color(0xFFFBF6EA)),
      _ => (AppColors.goldSoft, Colors.white),
    };
    return Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: border, width: 1.2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Text(
                letter,
                style: const TextStyle(
                  color: AppColors.gold,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (status == _OptionStatus.correct)
                const Icon(Icons.check, color: Color(0xFF3E9B5A)),
              if (status == _OptionStatus.wrong)
                const Icon(Icons.close, color: PlayfulColors.red),
            ],
          ),
        ),
      ),
    );
  }
}

class _LetterBadge extends StatelessWidget {
  const _LetterBadge({required this.letter});

  final String letter;

  @override
  Widget build(BuildContext context) => Container(
    width: 30,
    height: 30,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
      border: Border.all(color: PlayfulColors.outline, width: 2),
    ),
    child: Text(
      letter,
      style: const TextStyle(
        color: PlayfulColors.outline,
        fontSize: 16,
        shadows: [],
      ),
    ),
  );
}

class _Feedback extends StatelessWidget {
  const _Feedback({
    required this.answer,
    required this.timedOut,
    required this.currency,
    required this.playful,
  });

  final TriviaAnswer answer;
  final bool timedOut;
  final String currency;
  final bool playful;

  @override
  Widget build(BuildContext context) {
    final title = answer.correct
        ? '¡Muy bien!'
        : (timedOut ? '¡Se acabó el tiempo!' : '¡Casi!');
    final color = answer.correct ? const Color(0xFF3E9B5A) : PlayfulColors.red;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (answer.stepsAwarded > 0)
                    Text(
                      '+${answer.stepsAwarded} $currency',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF6A4BB8),
                      ),
                    ),
                  if (answer.espigasAwarded > 0)
                    Text(
                      '+${answer.espigasAwarded} ${AppScope.of(context).config.economy.food}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF8A5A00),
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (answer.explanation != null && answer.explanation!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              answer.explanation!,
              style: const TextStyle(
                fontSize: 16,
                height: 1.3,
                color: AppColors.textPrimary,
              ),
            ),
          ],
          if (answer.reference != null && answer.reference!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.menu_book_outlined,
                  size: 18,
                  color: AppColors.gold,
                ),
                const SizedBox(width: 6),
                Text(
                  answer.reference!,
                  style: const TextStyle(
                    fontStyle: FontStyle.italic,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
          if (answer.correct && answer.streak >= 2) ...[
            const SizedBox(height: 6),
            Text(
              '🔥 ${answer.streak} seguidas: ¡más $currency!',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: PlayfulColors.orange,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({
    required this.characterId,
    required this.correct,
    required this.total,
    required this.steps,
    required this.newLevel,
    required this.levelName,
    required this.stepsName,
    required this.onAgain,
  });

  final String characterId;
  final int correct;
  final int total;
  final int steps;

  /// Nivel alcanzado si subió durante la ronda.
  final int? newLevel;
  final String levelName;
  final String stepsName;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final stars = total == 0 ? 0 : (correct * 3 / total).round();
    return _Message(
      characterId: characterId,
      mood: Reacciones.porEstrellas(stars),
      text: [
        if (newLevel != null) '¡Ahora eres $levelName!',
        '$correct de $total correctas',
        '+$steps $stepsName',
      ].join('\n'),
      extra: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 3; i++)
            Icon(
              i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
              size: 52,
              color: PlayfulColors.yellow,
            ),
        ],
      ),
      primary: ('Jugar otra vez', onAgain),
      secondary: ('Volver al menú', () => Navigator.of(context).maybePop()),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.characterId,
    required this.mood,
    required this.text,
    required this.primary,
    this.secondary,
    this.extra,
  });

  final String characterId;
  final MascotMood mood;
  final String text;
  final (String, VoidCallback) primary;
  final (String, VoidCallback)? secondary;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
        children: [
          Center(
            child: MascotAvatar(
              characterId: characterId,
              mood: mood,
              size: box.maxWidth * 0.5,
            ),
          ),
          ?extra,
          const SizedBox(height: 8),
          SceneText(text, fontSize: 24),
          const SizedBox(height: 24),
          AppButton(
            label: primary.$1,
            color: PlayfulColors.green,
            onPressed: primary.$2,
          ),
          if (secondary != null) ...[
            const SizedBox(height: 12),
            AppButton(
              label: secondary!.$1,
              color: PlayfulColors.blue,
              compact: true,
              onPressed: secondary!.$2,
            ),
          ],
        ],
      ),
    );
  }
}

/// Al entrar: jugar solo o desafiar a un amigo, con los desafíos de Trivia.
class _Menu extends StatelessWidget {
  const _Menu({
    required this.characterId,
    required this.onSolo,
    required this.onDesafiar,
  });

  final String characterId;
  final VoidCallback onSolo;
  final VoidCallback onDesafiar;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 8, 28, 28),
      children: [
        Center(
          child: MascotAvatar(
            characterId: characterId,
            mood: MascotMood.thinking,
            size: 170,
          ),
        ),
        const SizedBox(height: 8),
        const SceneText(
          'Responde preguntas de la Biblia y gana Pasos.',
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
        const SizedBox(height: 14),
        AppButton(
          label: 'Desafiar a un amigo',
          color: PlayfulColors.blue,
          icon: const Icon(Icons.people_alt_rounded),
          onPressed: onDesafiar,
        ),
        const DesafiosPanel(juego: JuegoDesafio.trivia),
      ],
    );
  }
}
