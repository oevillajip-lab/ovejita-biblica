// ¡A girar!: la pregunta y sus opciones.
part of '../roulette_screen.dart';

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
  String _errorText = Interfaz.t(
    'roulette.pregunta.no_pude_traer_la_pregunta',
    'No pude traer la pregunta.',
  );
  bool _sending = false;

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
            ? Interfaz.t(
                'roulette.pregunta.ya_respondiste_todas_las_preguntas_de',
                'Ya respondiste todas las preguntas de esta categoría esta semana. ¡Gira de nuevo!',
              )
            : _errorText;
      });
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'roulette_screen.load');
      if (mounted) {
        setState(() {
          _error = true;
          _errorText = PreguntasGuardadas.instancia.cantidad == 0
              ? textoSinPreguntasGuardadas()
              : Interfaz.t(
                  'roulette.pregunta.no_pude_traer_la_pregunta_2',
                  'No pude traer la pregunta.',
                );
        });
      }
    }
  }

  /// Dejar la pregunta sin responder.
  ///
  /// No cuesta vida ni da premio: se vuelve a la ruleta como si no hubiera
  /// pasado nada. Se pregunta antes para que nadie salga sin querer.
  Future<void> _salir() async {
    final seguro = await showGameDialog(
      context,
      title: Interfaz.t(
        'roulette.pregunta.salir_titulo',
        '¿Dejar la pregunta?',
      ),
      message: Interfaz.t(
        'roulette.pregunta.salir_texto',
        'Volvés a la ruleta sin responder. No perdés ninguna vida.',
      ),
      confirmLabel: Interfaz.t('roulette.pregunta.salir_si', 'Salir'),
      cancelLabel: Interfaz.t('roulette.pregunta.salir_no', 'Seguir jugando'),
    );
    if (seguro && mounted) Navigator.pop(context);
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
      if (a.aviso case final aviso?) showGameToast(context, aviso);
      if (newLevel != null) await showLevelUp(context, newLevel);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'roulette_screen.choose');
      if (!mounted) return;
      // Se cortó internet: otra pregunta de la categoría, del teléfono.
      final otra = fallo is SinConexionTrivia
          ? _repo!.preguntaDelTelefono(widget.category.id)
          : null;
      if (otra != null) {
        setState(() {
          _question = otra;
          _chosen = null;
          _sending = false;
        });
        showGameToast(context, textoSeguimosSinConexion());
        return;
      }
      setState(() => _sending = false);
      if (fallo is SinConexionTrivia) {
        showGameToast(context, textoSinPreguntasGuardadas());
        return;
      }
      showGameToast(
        context,
        Interfaz.t(
          'roulette.pregunta.no_hay_conexion_intenta_de_n',
          'No hay conexión. Intenta de nuevo.',
        ),
      );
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
                          id: 'roulette.pregunta.reintentar',
                          label: Interfaz.t(
                            'roulette.pregunta.reintentar_2',
                            'Reintentar',
                          ),
                          color: PlayfulColors.green,
                          onPressed: _load,
                        ),
                        const SizedBox(height: 10),
                        AppButton(
                          id: 'roulette.pregunta.volver',
                          label: Interfaz.t(
                            'roulette.pregunta.volver_2',
                            'Volver',
                          ),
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
              // «Seguir» fijo abajo, siempre a la vista aunque la pregunta o
              // la explicación sean largas: lo que se desliza es el texto.
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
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
                              // Salir sin responder: no cuesta vida ni da
                              // premio, pero nadie queda encerrado.
                              if (a == null)
                                IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    color: Colors.white,
                                    size: 28,
                                  ),
                                  tooltip: Interfaz.t(
                                    'roulette.pregunta.salir',
                                    'Salir',
                                  ),
                                  onPressed: _salir,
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
                              style: TextStyle(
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
                                              ? Interfaz.t(
                                                  'roulette.pregunta.bien_ya_tenias_esta_categoria',
                                                  '¡Bien! (ya tenías esta categoría)',
                                                )
                                              : Interfaz.f(
                                                  'roulette.pregunta.ganaste',
                                                  '¡Ganaste {1}!',
                                                  [cat.name],
                                                ))
                                        : Interfaz.t(
                                            'roulette.pregunta.casi_pierdes_un_corazon',
                                            '¡Casi! Pierdes un corazón.',
                                          ),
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
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                  if (a.reference != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      a.reference!,
                                      style: TextStyle(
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
                          ],
                        ],
                      ),
                    ),
                    if (a != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                        child: AppButton(
                          id: 'roulette.pregunta.seguir',
                          label: Interfaz.t(
                            'roulette.pregunta.seguir_2',
                            'Seguir',
                          ),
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
                      ),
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
      child: BotonServidor(
        id: 'roulette.pregunta.toque_toque',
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
                  const IconoJuego(
                    IconoJuego.check,
                    size: 32,
                    conFondo: true,
                  ),
                if (state == _OptState.wrong)
                  const IconoJuego(
                    IconoJuego.cruz,
                    size: 32,
                    conFondo: true,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
