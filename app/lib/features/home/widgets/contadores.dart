// Inicio: nivel, espigas, talentos, lamparitas y globito de cantidad.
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
      message:
          'Faltan ${level.toNext} $stepsName para el nivel ${level.level + 1}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
        decoration: _cardDecoration(playful),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: playful ? PlayfulColors.purple : Colors.white,
                border: Border.all(
                  color: playful ? PlayfulColors.outline : AppColors.gold,
                  width: playful ? 2.5 : 1,
                ),
              ),
              child: Text(
                '${level.level}',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: playful ? Colors.white : AppColors.gold,
                ),
              ),
            ),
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
                    style: const TextStyle(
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
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const PasosIcon(size: 13, color: AppColors.textSecondary),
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
                    style: const TextStyle(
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
      title: 'Lámparas: ${state.lamps} de ${AppState.lampsMax}',
      message:
          'Cada partida usa una Lámpara. '
          '${wait == null ? 'Están todas encendidas.' : 'La próxima se enciende en ${(wait.inSeconds / 60).ceil()} min.'}\n\n'
          'Se enciende una cada 30 minutos. También puedes ganar más '
          '${reads ? 'leyendo capítulos de la Biblia' : 'mirando historias'} '
          '(varias por día, cada vez una distinta), con algunas misiones y, '
          'a veces, aparece una lamparita mientras juegas.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final state = widget.state;
    final lamps = state.lamps;
    final wait = state.nextLampIn;
    return Semantics(
      label: '$lamps Lámparas',
      button: true,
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
                    '$lamps/${AppState.lampsMax}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      height: 1.1,
                    ),
                  ),
                  if (wait != null)
                    Text(
                      '${(wait.inSeconds / 60).ceil()} min',
                      style: const TextStyle(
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
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: PlayfulColors.red,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 2.5),
    ),
    child: Text(
      '$count',
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w700,
        fontSize: 13,
      ),
    ),
  );
}
