import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../mascot/mascot_avatar.dart';

/// Paso 2: elegir el tono de piel de la ovejita (la lana siempre es blanca).
/// Los accesorios se suman más adelante, cuando estén dibujados.
class LookStep extends StatelessWidget {
  const LookStep({super.key, required this.tones, required this.selected, required this.onSelected});

  final Map<String, String> tones;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('Elige tu ovejita', style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 24),
        Center(child: MascotAvatar(skinColor: colorFromHex(tones[selected]!), size: 190)),
        const SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 14,
          runSpacing: 14,
          children: [
            for (final entry in tones.entries)
              GestureDetector(
                onTap: () => onSelected(entry.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: colorFromHex(entry.value),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: entry.key == selected ? AppColors.gold : AppColors.goldSoft,
                      width: entry.key == selected ? 3 : 1.5,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
