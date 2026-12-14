import 'package:material_ui/material_ui.dart';

import '../../../core/profile/age_group.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/ui/app_background.dart';
import '../../../core/interfaz/interfaz.dart';
import '../../../core/interfaz/boton_servidor.dart';
import '../../../core/ui/icono_juego.dart';

/// Paso 1: elegir el rango de edad. Define juegos, contenido y estilo.
class AgeStep extends StatelessWidget {
  const AgeStep({super.key, required this.selected, required this.onSelected});

  final AgeGroup? selected;
  final ValueChanged<AgeGroup> onSelected;

  static Map<AgeGroup, String> get _hints => {
    AgeGroup.kids3to6: Interfaz.t(
      'steps.age_step.juegos_con_imagenes_y_voz',
      'Juegos con imágenes y voz',
    ),
    AgeGroup.kids7to11: Interfaz.t(
      'steps.age_step.historias_minijuegos_y_trivias_simples',
      'Historias, minijuegos y trivias simples',
    ),
    AgeGroup.teens12to17: Interfaz.t(
      'steps.age_step.trivias_y_desafios',
      'Trivias y desafíos',
    ),
    AgeGroup.adults: Interfaz.t(
      'steps.age_step.trivias_profundas_desafios_y_lectura',
      'Trivias profundas, desafíos y lectura',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          Interfaz.t('steps.age_step.quien_va_a_jugar', '¿Quién va a jugar?'),
          style: text.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: TextoFondo.fuerte(context),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          Interfaz.t(
            'steps.age_step.asi_elegimos_los_juegos_y_la',
            'Así elegimos los juegos y las historias.',
          ),
          style: text.bodyMedium?.copyWith(color: TextoFondo.suave(context)),
        ),
        const SizedBox(height: 24),
        for (final group in AgeGroup.values) ...[
          _AgeOption(
            label: group.label,
            hint: _hints[group]!,
            selected: group == selected,
            onTap: () => onSelected(group),
          ),
          const SizedBox(height: 12),
        ],
        if (selected?.isKid ?? false)
          Text(
            Interfaz.t(
              'steps.age_step.un_adulto_debe_acompanar_a_l',
              'Un adulto debe acompañar a los más chicos al crear la cuenta.',
            ),
            style: text.bodySmall?.copyWith(color: TextoFondo.suave(context)),
          ),
      ],
    );
  }
}

class _AgeOption extends StatelessWidget {
  const _AgeOption({
    required this.label,
    required this.hint,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.goldSoft : AppColors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.gold, width: selected ? 2 : 1),
      ),
      child: BotonServidor(
        id: 'steps.age_step.toque_toque',
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        hint,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                selected
                    ? const IconoJuego(IconoJuego.check, size: 30)
                    : Icon(Icons.circle_outlined, color: AppColors.gold),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
