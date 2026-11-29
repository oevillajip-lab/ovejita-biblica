import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/nav_buttons.dart';
import '../../features/mascot/mascot_avatar.dart';
import 'trivia_repository.dart';

/// Colores de las 4 respuestas (sin verde ni rojo, que indican acierto y error).
const _answerColors = [
  PlayfulColors.blue,
  PlayfulColors.orange,
  PlayfulColors.purple,
  PlayfulColors.yellow,
];

enum _Phase { loading, error, asking, sending, answered, finished }

/// Pantalla de la trivia: el personaje hace la pregunta en un globo, hay
/// barra de progreso, reloj (solo jóvenes y adultos) y 4 respuestas.
class TriviaScreen extends StatefulWidget {
  const TriviaScreen({super.key, this.roundSize = 5, this.adultSeconds = 20});

  final int roundSize;

  /// Segundos por pregunta para jóvenes y adultos (0 = sin reloj).
  /// Los niños juegan sin reloj, a su ritmo.
  final int adultSeconds;

  @override
  State<TriviaScreen> createState() => _TriviaScreenState();
}

class _TriviaScreenState extends State<TriviaScreen> {
  TriviaRepository? _repo;
  _Phase _phase = _Phase.loading;
  List<TriviaQuestion> _questions = const [];
  int _index = 0;
  int? _chosen;
  TriviaAnswer? _answer;
  int _correctCount = 0;
  int _stepsEarned = 0;
  int _pointsEarned = 0;
  int _levelAtStart = 1;
  int _levelNow = 1;
  Timer? _timer;
  int _secondsLeft = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_repo == null) {
      _repo = TriviaRepository(AppScope.of(context).client);
      _load();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  int get _seconds =>
      AppScope.of(context).ageGroup.isKid ? 0 : widget.adultSeconds;

  Future<void> _load() async {
    setState(() {
      _phase = _Phase.loading;
      _index = 0;
      _correctCount = 0;
      _stepsEarned = 0;
      _pointsEarned = 0;
      _levelAtStart = AppScope.of(context).level.level;
      _levelNow = _levelAtStart;
    });
    try {
      final round = await _repo!.fetchRound(size: widget.roundSize);
      if (!mounted) return;
      if (round.isEmpty) {
        setState(() => _phase = _Phase.error);
        return;
      }
      _questions = round;
      _startQuestion();
    } catch (_) {
      if (mounted) setState(() => _phase = _Phase.error);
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
      app.setBalance(result.balance);
      if (result.points != null) app.setPoints(result.points!);
      setState(() {
        _answer = result;
        _phase = _Phase.answered;
        if (result.correct) _correctCount++;
        _stepsEarned += result.stepsAwarded;
        _pointsEarned += result.pointsAwarded;
        _levelNow = app.level.level;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay conexión. Intenta de nuevo.')),
      );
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
      case _Phase.loading:
        return const Center(child: CircularProgressIndicator());
      case _Phase.error:
        return _Message(
          characterId: characterId,
          mood: MascotMood.sad,
          text: 'No pude traer las preguntas. Revisa tu conexión.',
          primary: ('Reintentar', _load),
        );
      case _Phase.finished:
        return _Results(
          characterId: characterId,
          correct: _correctCount,
          total: _questions.length,
          steps: _stepsEarned,
          points: _pointsEarned,
          newLevel: _levelNow > _levelAtStart ? _levelNow : null,
          currency: state.config.currency.name,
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
          currency: state.config.currency.name,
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
        Text(
          '$number/$total',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: playful ? PlayfulColors.outline : AppColors.textPrimary,
          ),
        ),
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
                        color: AppColors.gold,
                      ),
                    ),
                  if (answer.pointsAwarded > 0)
                    Text(
                      '+${answer.pointsAwarded} puntos',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: PlayfulColors.purple,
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
              '🔥 ${answer.streak} seguidas: ¡más puntos!',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: PlayfulColors.orange,
              ),
            ),
          ],
          if (answer.correct && answer.stepsAwarded == 0) ...[
            const SizedBox(height: 6),
            Text(
              'Ya ganaste el máximo de $currency de hoy. ¡Sigue practicando!',
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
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
    required this.points,
    required this.newLevel,
    required this.currency,
    required this.onAgain,
  });

  final String characterId;
  final int correct;
  final int total;
  final int steps;
  final int points;

  /// Nivel alcanzado si subió durante la ronda.
  final int? newLevel;
  final String currency;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final good = correct * 2 >= total;
    final stars = total == 0 ? 0 : (correct * 3 / total).round();
    return _Message(
      characterId: characterId,
      mood: good || newLevel != null
          ? MascotMood.celebrating
          : MascotMood.happy,
      text: [
        if (newLevel != null) '¡Subiste al nivel $newLevel!',
        '$correct de $total correctas',
        '+$steps $currency · +$points puntos',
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
    final playful = AppStyleData.of(context).isPlayful;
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
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: playful ? PlayfulColors.outline : AppColors.textPrimary,
            ),
          ),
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
