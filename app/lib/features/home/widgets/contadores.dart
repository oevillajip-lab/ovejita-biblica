// Inicio: nivel, espigas, talentos y lamparitas.
part of '../home_screen.dart';

/// Nivel con su nombre ("Peregrino"), los Pasos y la barrita al próximo nivel.
class _LevelPill extends StatelessWidget {
  const _LevelPill({
    required this.level,
    required this.name,
    required this.stepsName,
  });

  final PlayerLevel level;
  final String name;
  final String stepsName;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Tooltip(
      message: Interfaz.f(
        'home.contadores.faltan_para_el_nivel',
        'Faltan {1} {2} para el nivel {3}',
        [level.toNext, stepsName, level.level + 1],
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
        decoration: _cardDecoration(playful),
        child: Row(
          children: [
            SelloNivel(nivel: level.level),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: level.progress,
                            minHeight: 8,
                            backgroundColor: AppColors.apagado,
                            color: playful
                                ? PlayfulColors.purple
                                : AppColors.gold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${level.steps}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      PasosIcon(size: 13, color: AppColors.textSecondary),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Contador con ícono (Espigas, Talentos).
class _Counter extends StatelessWidget {
  const _Counter({
    required this.icon,
    required this.value,
    required this.label,
  });

  final Widget icon;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Semantics(
      label: '$value $label',
      child: Tooltip(
        message: label,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
          decoration: _cardDecoration(playful),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              const SizedBox(width: 6),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    numeroCorto(value),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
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

/// Lámparas para jugar: cuántas hay y cuánto falta para la próxima.
/// Tocarla explica cómo se consiguen.
class _LampCounter extends StatefulWidget {
  const _LampCounter({required this.state});

  final AppState state;

  @override
  State<_LampCounter> createState() => _LampCounterState();
}

class _LampCounterState extends State<_LampCounter> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _explain() {
    final state = widget.state;
    final wait = state.nextLampIn;
    final reads = state.ageGroup.leeBiblia;
    showGameDialog(
      context,
      picture: const LamparaIcon(size: 64),
      title: Interfaz.f('home.contadores.lamparas_de', 'Lámparas: {1} de {2}', [
        state.lamps,
        state.lampsMax,
      ]),
      message: Interfaz.f(
        'home.contadores.n_n_tambien_puedes_ganar_mas',
        '{1}{2}\n\n{3} También puedes ganar más {4} (varias por día, cada vez una distinta), con algunas misiones y, a veces, aparece una lamparita mientras juegas.',
        [
          Interfaz.t(
            'home.contadores.cada_partida_usa_una_lampara',
            'Cada partida usa una Lámpara. ',
          ),
          wait == null
              ? Interfaz.t(
                  'home.contadores.estan_todas_encendidas',
                  'Están todas encendidas.',
                )
              : Interfaz.f(
                  'home.contadores.la_proxima_se_enciende_en_min',
                  'La próxima se enciende en {1} min.',
                  [(wait.inSeconds / 60).ceil()],
                ),
          MensajesServidor.de(
            'texto_lamparas_recarga',
            Interfaz.t(
              'home.contadores.se_encienden_solas_con_el_tiempo',
              'Se encienden solas con el tiempo.',
            ),
          ),
          reads
              ? Interfaz.t(
                  'home.contadores.leyendo_capitulos_de_la_biblia',
                  'leyendo capítulos de la Biblia',
                )
              : Interfaz.t(
                  'home.contadores.mirando_historias',
                  'mirando historias',
                ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final state = widget.state;
    final lamps = state.lamps;
    final wait = state.nextLampIn;
    return Semantics(
      label: Interfaz.f('home.contadores.lamparas', '{1} Lámparas', [lamps]),
      button: true,
      child: BotonServidor(
        id: 'home.contadores.toque_toque',
        child: GestureDetector(
          onTap: _explain,
          child: Container(
            padding: const EdgeInsets.fromLTRB(6, 3, 12, 3),
            decoration: _cardDecoration(playful),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                LamparaIcon(size: 30, lit: lamps > 0),
                const SizedBox(width: 4),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$lamps/${state.lampsMax}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        height: 1.1,
                      ),
                    ),
                    if (wait != null)
                      Text(
                        Interfaz.f('home.contadores.min', '{1} min', [
                          (wait.inSeconds / 60).ceil(),
                        ]),
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                          height: 1.1,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
