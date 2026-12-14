// Trivia: la pregunta, sus opciones y el progreso.
part of '../trivia_screen.dart';

class _QuestionView extends StatefulWidget {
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
  State<_QuestionView> createState() => _QuestionViewState();
}

class _QuestionViewState extends State<_QuestionView> {
  /// Para traer «Siguiente» (y la explicación) a la vista al responder.
  final _llaveSiguiente = GlobalKey();

  @override
  void didUpdateWidget(_QuestionView old) {
    super.didUpdateWidget(old);
    // Recién contestó: la explicación y «Siguiente» aparecen abajo, así que
    // la pantalla sube sola hasta ellos (nada queda cortado).
    if (old.answer == null && widget.answer != null) {
      unawaited(_mostrarSiguiente());
    }
  }

  Future<void> _mostrarSiguiente() async {
    // Un cuadro para que «Siguiente» ya esté dibujado.
    await WidgetsBinding.instance.endOfFrame;
    final destino = _llaveSiguiente.currentContext;
    if (!mounted || destino == null || !destino.mounted) return;
    await Scrollable.ensureVisible(
      destino,
      alignment: 1,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final question = widget.question;
    final answer = widget.answer;
    final answered = answer != null;
    final mood = !answered
        ? (widget.sending ? MascotMood.thinking : MascotMood.idle)
        : (answer.correct ? MascotMood.celebrating : MascotMood.wrongAnswer);

    // El reloj y el avance quedan fijos arriba; el resto se desliza. Al
    // responder, la pantalla sube sola hasta «Siguiente» en vez de dejarlo
    // clavado abajo tapando las opciones (docs/diseno.md).
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ProgressRow(
            number: widget.number,
            total: widget.total,
            seconds: widget.seconds,
            secondsLeft: widget.secondsLeft,
            answered: answered || widget.sending,
          ),
          const SizedBox(height: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Encabezado(
                      pregunta: question.question,
                      characterId: widget.characterId,
                      mood: mood,
                      hablando: !answered && !widget.sending,
                      ancho: box.maxWidth,
                      leer: [
                        question.question,
                        for (final (i, o) in question.options.indexed)
                          Interfaz.f(
                            'trivia.pregunta.opcion',
                            'Opción {1}: {2}.',
                            [i + 1, o],
                          ),
                      ].join(' '),
                    ),
                    const SizedBox(height: 18),
                    for (var i = 0; i < question.options.length; i++) ...[
                      _OptionButton(
                        label: question.options[i],
                        letter: String.fromCharCode(65 + i),
                        color: _answerColors[i % _answerColors.length],
                        status: !answered
                            ? (widget.chosen == i
                                  ? _OptionStatus.chosen
                                  : _OptionStatus.normal)
                            : i == answer.correctIndex
                            ? _OptionStatus.correct
                            : (widget.chosen == i
                                  ? _OptionStatus.wrong
                                  : _OptionStatus.dimmed),
                        onTap: answered || widget.sending
                            ? null
                            : () => widget.onChoose(i),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (answered) ...[
                      const SizedBox(height: 6),
                      _Feedback(
                        answer: answer,
                        timedOut:
                            widget.chosen == TriviaRepository.timeoutChoice,
                        currency: widget.currency,
                        playful: playful,
                      ),
                      const SizedBox(height: 12),
                      AppButton(
                        id: 'trivia.pregunta.boton',
                        key: _llaveSiguiente,
                        label: widget.isLast
                            ? Interfaz.t(
                                'trivia.pregunta.ver_resultado',
                                'Ver resultado',
                              )
                            : Interfaz.t(
                                'trivia.pregunta.siguiente',
                                'Siguiente',
                              ),
                        color: PlayfulColors.green,
                        onPressed: widget.onNext,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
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

/// La ovejita, la pregunta y el botón de escuchar.
///
/// Con la ovejita al lado, a la burbuja le queda la mitad del ancho de la
/// pantalla. Una pregunta corta entra bien así, pero una larga se parte en
/// una docena de renglones y empuja las respuestas fuera de la vista.
///
/// Por eso, pasada cierta cantidad de letras, la pregunta se lleva el ancho
/// completo y la ovejita baja debajo, al lado del botón de escuchar.
class _Encabezado extends StatelessWidget {
  const _Encabezado({
    required this.pregunta,
    required this.characterId,
    required this.mood,
    required this.hablando,
    required this.ancho,
    required this.leer,
  });

  final String pregunta;
  final String characterId;
  final MascotMood mood;
  final bool hablando;
  final double ancho;
  final String leer;

  @override
  Widget build(BuildContext context) {
    final oveja = MascotAvatar(
      characterId: characterId,
      mood: mood,
      talking: hablando,
      size: ancho * (preguntaLarga(pregunta) ? 0.22 : 0.3),
    );
    final boton = BotonLeer(texto: leer);

    if (!preguntaLarga(pregunta)) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          oveja,
          const SizedBox(width: 8),
          Expanded(child: _Bubble(text: pregunta)),
          boton,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Bubble(text: pregunta),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [oveja, const Spacer(), boton],
        ),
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
      child: TextoQueSeDesliza(
        text,
        // Una pregunta larga (con versículo) se queda en su cuadro y baja
        // sola, sin empujar las respuestas.
        alturaMaxima: MediaQuery.sizeOf(context).height * 0.26,
        estilo: TextStyle(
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
      _OptionStatus.correct => const IconoJuego(
        IconoJuego.check,
        size: 32,
        conFondo: true,
      ),
      _OptionStatus.wrong => const IconoJuego(
        IconoJuego.cruz,
        size: 32,
        conFondo: true,
      ),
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
          // Todas las respuestas arrancan en la misma columna.
          aLaIzquierda: true,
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
                const IconoJuego(IconoJuego.check, size: 30),
              if (status == _OptionStatus.wrong)
                const IconoJuego(IconoJuego.cruz, size: 30),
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
