// ¡A girar!: menú, la ruleta y el final.
part of '../roulette_screen.dart';

class _Menu extends StatelessWidget {
  const _Menu({required this.onSolo});

  final VoidCallback onSolo;

  Future<void> _desafiar(BuildContext context) => Navigator.of(context).push(
    RutaServidor<void>(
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
          SceneText(
            Interfaz.t(
              'roulette.ruleta.gira_la_rueda_responde_y_gan',
              'Gira la rueda, responde y gana las 5 categorías.\n¡Tienes 3 corazones!',
            ),
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
          const SizedBox(height: 24),
          AppButton(
            id: 'roulette.ruleta.jugar_solo',
            label: Interfaz.t('roulette.ruleta.jugar_solo_2', 'Jugar solo'),
            color: PlayfulColors.green,
            icon: const Icon(Icons.person_rounded),
            onPressed: onSolo,
          ),
          // Los de 3 a 6 años juegan con dibujos: el desafío es de lectura.
          if (AppScope.of(context).ageGroup.readsText) ...[
            const SizedBox(height: 14),
            AppButton(
              id: 'roulette.ruleta.desafiar_a_un_amigo',
              label: Interfaz.t(
                'roulette.ruleta.desafiar_a_un_amigo_2',
                'Desafiar a un amigo',
              ),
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
            id: 'roulette.ruleta.boton',
            label: canSpin
                ? Interfaz.t('roulette.ruleta.girar', '¡GIRAR!')
                : 'Girando...',
            color: PlayfulColors.yellow,
            onPressed: canSpin ? onSpin : null,
          ),
        ],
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
          won
              ? Interfaz.t(
                  'roulette.ruleta.ganaste_las_5_categorias',
                  '¡Ganaste las 5 categorías!',
                )
              : Interfaz.t(
                  'roulette.ruleta.se_acabaron_los_corazones',
                  'Se acabaron los corazones',
                ),
          fontSize: 28,
        ),
        const SizedBox(height: 6),
        SceneText(
          Interfaz.f('roulette.ruleta.de_categorias', '{1} de {2} categorías', [
            categories,
            RouletteCategory.all.length,
          ]),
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
          id: 'roulette.ruleta.jugar_otra_vez',
          label: Interfaz.t(
            'roulette.ruleta.jugar_otra_vez_2',
            'Jugar otra vez',
          ),
          color: PlayfulColors.green,
          onPressed: onAgain,
        ),
        const SizedBox(height: 12),
        AppButton(
          id: 'roulette.ruleta.volver',
          label: Interfaz.t('roulette.ruleta.volver_2', 'Volver'),
          compact: true,
          color: PlayfulColors.blue,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}
