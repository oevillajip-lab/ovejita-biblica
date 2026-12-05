// Trivia: la pregunta, sus opciones y el progreso.
part of '../trivia_screen.dart';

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

    // Todo entra en la pantalla (docs/diseno.md): la pregunta y sus
    // opciones se achican si son largas, y «Siguiente» queda siempre fijo
    // abajo, nunca escondido.
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ProgressRow(
            number: number,
            total: total,
            seconds: seconds,
            secondsLeft: secondsLeft,
            answered: answered || sending,
          ),
          const SizedBox(height: 12),
          Expanded(
            child: AjustarAlto(
              child: LayoutBuilder(
                builder: (context, box) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                        // Leer en voz alta la pregunta y sus opciones.
                        BotonLeer(
                          texto: [
                            question.question,
                            for (final (i, o) in question.options.indexed)
                              Interfaz.f(
                                'trivia.pregunta.opcion',
                                'Opción {1}: {2}.',
                                [i + 1, o],
                              ),
                          ].join(' '),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    for (var i = 0; i < question.options.length; i++) ...[
                      _OptionButton(
                        label: question.options[i],
                        letter: String.fromCharCode(65 + i),
                        color: _answerColors[i % _answerColors.length],
                        status: !answered
                            ? (chosen == i
                                  ? _OptionStatus.chosen
                                  : _OptionStatus.normal)
                            : i == answer!.correctIndex
                            ? _OptionStatus.correct
                            : (chosen == i
                                  ? _OptionStatus.wrong
                                  : _OptionStatus.dimmed),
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
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (answered) ...[
            const SizedBox(height: 12),
            AppButton(
              id: 'trivia.pregunta.boton',
              label: isLast
                  ? Interfaz.t('trivia.pregunta.ver_resultado', 'Ver resultado')
                  : Interfaz.t('trivia.pregunta.siguiente', 'Siguiente'),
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
                style: TextStyle(
                  color: AppColors.gold,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 16, color: AppColors.textPrimary),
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
