// Trivia: respuesta, resultados, mensajes y menú.
part of '../trivia_screen.dart';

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
        ? Interfaz.t('trivia.pantallas.muy_bien', '¡Muy bien!')
        : (timedOut
              ? Interfaz.t(
                  'trivia.pantallas.se_acabo_el_tiempo',
                  '¡Se acabó el tiempo!',
                )
              : Interfaz.t('trivia.pantallas.casi', '¡Casi!'));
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
          if (answer.sinConexion) ...[
            Text(
              answer.repaso ? textoRepasoSinPremio() : textoPremioPendiente(),
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 6),
          ],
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
              style: TextStyle(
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
                Icon(Icons.menu_book_outlined, size: 18, color: AppColors.gold),
                const SizedBox(width: 6),
                Text(
                  answer.reference!,
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
          if (answer.correct && answer.streak >= 2) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const IconoJuego(IconoJuego.racha, size: 22),
                const SizedBox(width: 4),
                Text(
                  Interfaz.f(
                    'trivia.pantallas.seguidas_mas',
                    '{1} seguidas: ¡más {2}!',
                    [answer.streak, currency],
                  ),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: PlayfulColors.orange,
                  ),
                ),
              ],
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
        if (newLevel != null)
          Interfaz.f('trivia.pantallas.ahora_eres', '¡Ahora eres {1}!', [
            levelName,
          ]),
        Interfaz.f('trivia.pantallas.de_correctas', '{1} de {2} correctas', [
          correct,
          total,
        ]),
        '+$steps $stepsName',
      ].join('\n'),
      extra: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: EstrellaIcon(size: 52, ganada: i < stars),
            ),
        ],
      ),
      primary: (
        Interfaz.t('trivia.pantallas.jugar_otra_vez', 'Jugar otra vez'),
        onAgain,
      ),
      secondary: (
        Interfaz.t('trivia.pantallas.volver_al_menu', 'Volver al menú'),
        () => Navigator.of(context).maybePop(),
      ),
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
            id: 'trivia.pantallas.boton_3',
            label: primary.$1,
            color: PlayfulColors.green,
            onPressed: primary.$2,
          ),
          if (secondary != null) ...[
            const SizedBox(height: 12),
            AppButton(
              id: 'trivia.pantallas.boton_4',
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
        SceneText(
          Interfaz.t(
            'trivia.pantallas.responde_preguntas_de_la_bib',
            'Responde preguntas de la Biblia y gana Pasos.',
          ),
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        const SizedBox(height: 24),
        AppButton(
          id: 'trivia.pantallas.jugar_solo',
          label: Interfaz.t('trivia.pantallas.jugar_solo_2', 'Jugar solo'),
          color: PlayfulColors.green,
          icon: const Icon(Icons.person_rounded),
          onPressed: onSolo,
        ),
        const SizedBox(height: 14),
        AppButton(
          id: 'trivia.pantallas.desafiar_a_un_amigo',
          label: Interfaz.t(
            'trivia.pantallas.desafiar_a_un_amigo_2',
            'Desafiar a un amigo',
          ),
          color: PlayfulColors.blue,
          icon: const Icon(Icons.people_alt_rounded),
          onPressed: onDesafiar,
        ),
        const DesafiosPanel(juego: JuegoDesafio.trivia),
      ],
    );
  }
}
