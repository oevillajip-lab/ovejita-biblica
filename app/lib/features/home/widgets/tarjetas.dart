// Inicio: panza de la ovejita, su nombre, la liga y el aviso sin conexión.
part of '../home_screen.dart';

/// Panza de la ovejita: cuánto comió y el botón para darle de comer (cada
/// comida cuesta varias espigas y la llena).
class _BellyCard extends StatelessWidget {
  const _BellyCard({
    required this.hunger,
    required this.rules,
    required this.espigas,
    required this.foodName,
    required this.busy,
    required this.onFeed,
  });

  final int hunger;
  final HungerRules rules;
  final int espigas;
  final String foodName;
  final bool busy;
  final VoidCallback onFeed;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final full = 100 - hunger;
    final color = full >= 60
        ? PlayfulColors.green
        : full >= 30
        ? PlayfulColors.yellow
        : PlayfulColors.red;
    final label = hunger >= rules.sadFrom
        ? 'Está triste: ¡tiene hambre!'
        : hunger >= rules.hungryFrom
        ? '¡Tiene hambre!'
        : full >= 90
        ? '¡Panza llena!'
        : full >= 60
        ? 'Comió bien'
        : 'Un poco de hambre';
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: _cardDecoration(playful, radius: 22),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      Interfaz.t('home.tarjetas.panza', 'Panza'),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: full / 100,
                    minHeight: 12,
                    backgroundColor: AppColors.apagado,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 150,
            child: AppButton(
              id: 'home.tarjetas.boton_3',
              label: 'Comer · ${rules.mealCost}',
              compact: true,
              color: PlayfulColors.green,
              busy: busy,
              icon: const EspigaIcon(size: 22),
              onPressed: espigas >= rules.mealCost && full < 100
                  ? onFeed
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _NameTag extends StatelessWidget {
  const _NameTag({required this.name, required this.playful});

  final String name;
  final bool playful;

  @override
  Widget build(BuildContext context) {
    if (!playful) {
      return Text(
        name,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      decoration: _cardDecoration(true, radius: 14),
      child: Text(
        name,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: PlayfulColors.outline,
        ),
      ),
    );
  }
}

/// Cartel grande de la liga en el inicio (Corderitos o Valientes): lleva al
/// modo Desafíos. Colorido en niños; dorado con letra blanca en el normal.
class _LigaBanner extends StatelessWidget {
  const _LigaBanner({required this.grupo, required this.onTap});

  final GrupoLiga grupo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    const blanco = Colors.white;
    final sombra = playful
        ? const [
            Shadow(
              color: PlayfulColors.outline,
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ]
        : null;
    return Material(
      color: playful ? PlayfulColors.purple : AppColors.gold,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: BotonServidor(
        id: 'home.tarjetas.toque_desafios',
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
            child: Row(
              children: [
                // El emblema ya trae el nombre de la liga escrito.
                SizedBox(
                  width: 128,
                  height: 128,
                  child: GameImage(grupo.emblema, semanticLabel: grupo.nombre),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      playful
                          ? SceneText(
                              Interfaz.t('home.tarjetas.desafios', 'DESAFÍOS'),
                              fontSize: 26,
                              letterSpacing: 1.2,
                              textAlign: TextAlign.start,
                            )
                          : Text(
                              Interfaz.t(
                                'home.tarjetas.desafios_2',
                                'Desafíos',
                              ),
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: blanco,
                              ),
                            ),
                      const SizedBox(height: 4),
                      Text(
                        Interfaz.t(
                          'home.tarjetas.desafia_gana_perlas_y_sube_d',
                          'Desafía, gana perlas y sube de liga',
                        ),
                        maxLines: 2,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: blanco,
                          shadows: sombra,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Aviso suave de que se está jugando sin conexión (y cuántas partidas
/// esperan para mandarse).
class _SinConexionChip extends StatelessWidget {
  const _SinConexionChip({required this.pending});

  final int pending;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF4FF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFB9D7F5), width: 2),
        ),
        child: Row(
          children: [
            const SinConexionDibujo(size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                pending == 0
                    ? 'Estás jugando sin conexión.'
                    : pending == 1
                    ? 'Sin conexión: 1 premio te espera al conectarte.'
                    : 'Sin conexión: $pending premios te esperan al conectarte.',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
