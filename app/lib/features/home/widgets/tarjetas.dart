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
        ? Interfaz.t(
            'home.tarjetas.esta_triste_tiene_hambre',
            'Está triste: ¡tiene hambre!',
          )
        : hunger >= rules.hungryFrom
        ? Interfaz.t('home.tarjetas.tiene_hambre', '¡Tiene hambre!')
        : hunger <= rules.bienAlimentada
        ? Interfaz.f(
            'home.tarjetas.bien_alimentada_premio',
            '¡Bien alimentada! +{1}% de {2} al jugar',
            [rules.premioPct, AppScope.of(context).config.economy.steps],
          )
        : full >= 90
        ? Interfaz.t('home.tarjetas.panza_llena', '¡Panza llena!')
        : full >= 60
        ? Interfaz.t('home.tarjetas.comio_bien', 'Comió bien')
        : Interfaz.t('home.tarjetas.un_poco_de_hambre', 'Un poco de hambre');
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
              label: Interfaz.f('home.tarjetas.comer', 'Comer · {1}', [
                rules.mealCost,
              ]),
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
    // Late suave para invitar a entrar: aquí se compite (la liga).
    return _Latido(
      child: Material(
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
                    child: GameImage(
                      grupo.emblema,
                      semanticLabel: grupo.nombre,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        playful
                            ? SceneText(
                                Interfaz.t(
                                  'home.tarjetas.desafios',
                                  'DESAFÍOS',
                                ),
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
                            '¡Entra a tu liga! Desafía, gana perlas y sube de rango',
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
      ),
    );
  }
}

/// Un latido suave y continuo (crece un poquito y vuelve), con unas
/// chispitas que brillan: llama a tocar sin molestar.
class _Latido extends StatefulWidget {
  const _Latido({required this.child});

  final Widget child;

  @override
  State<_Latido> createState() => _LatidoState();
}

class _LatidoState extends State<_Latido> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_c.value);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Transform.scale(scale: 1 + 0.025 * t, child: child),
            for (final (x, y, fase) in const [
              (0.08, -0.10, 0.0),
              (0.86, -0.12, 0.5),
              (0.95, 0.80, 0.25),
            ])
              Positioned.fill(
                child: Align(
                  alignment: Alignment(x * 2 - 1, y * 2 - 1),
                  child: Opacity(
                    opacity: ((t + fase) % 1.0),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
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
    // Una línea chica: se juega igual, solo informa.
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF4FF),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFB9D7F5), width: 1.5),
        ),
        child: Row(
          children: [
            const SinConexionDibujo(size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextoUnaLinea(
                  pending == 0
                      ? Interfaz.t(
                          'home.tarjetas.estas_jugando_sin_conexion',
                          'Estás jugando sin conexión.',
                        )
                      : pending == 1
                      ? Interfaz.t(
                          'home.tarjetas.sin_conexion_1_premio_te_espera',
                          'Sin conexión: 1 premio te espera al conectarte.',
                        )
                      : Interfaz.f(
                          'home.tarjetas.sin_conexion_premios_te_esperan_al',
                          'Sin conexión: {1} premios te esperan al conectarte.',
                          [pending],
                        ),
                  estilo: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
