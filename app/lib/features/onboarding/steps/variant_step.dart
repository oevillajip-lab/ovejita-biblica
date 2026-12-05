import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/ui/app_background.dart';
import '../../mascot/mascot_avatar.dart';
import '../../../core/interfaz/interfaz.dart';
import '../../../core/interfaz/boton_servidor.dart';

/// Paso 2: elegir entre la ovejita y el ovejito.
class VariantStep extends StatelessWidget {
  const VariantStep({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  /// 'ovejita' u 'ovejito'.
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          Interfaz.t(
            'steps.variant_step.elige_tu_personaje',
            'Elige tu personaje',
          ),
          style: text.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: TextoFondo.fuerte(context),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: _VariantCard(
                id: 'ovejita',
                label: Interfaz.t('steps.variant_step.ovejita', 'Ovejita'),
                selected: selected == 'ovejita',
                onTap: () => onSelected('ovejita'),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _VariantCard(
                id: 'ovejito',
                label: Interfaz.t('steps.variant_step.carnerito', 'Carnerito'),
                selected: selected == 'ovejito',
                onTap: () => onSelected('ovejito'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _VariantCard extends StatelessWidget {
  const _VariantCard({
    required this.id,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String id;
  final String label;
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
        id: 'steps.variant_step.toque_toque',
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
            child: Column(
              children: [
                MascotAvatar(characterId: id, size: 120),
                const SizedBox(height: 12),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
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
