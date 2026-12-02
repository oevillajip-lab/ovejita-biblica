import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_style.dart';
import 'glifo.dart';

/// Tarjeta de un minijuego en el menú. Colorida y grande para niños; blanca
/// con borde dorado para jóvenes y adultos.
class GameCard extends StatelessWidget {
  const GameCard({
    super.key,
    required this.title,
    required this.picture,
    required this.onTap,
    this.color = PlayfulColors.blue,
  });

  final String title;
  final Widget picture;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final shadow = Color.lerp(color, Colors.black, 0.28)!;

    final decoration = playful
        ? BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: PlayfulColors.outline, width: 3),
            boxShadow: [
              BoxShadow(
                color: shadow,
                offset: const Offset(0, 6),
                spreadRadius: -1,
              ),
            ],
          )
        : BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.goldSoft),
          );

    final titleStyle = playful
        ? const TextStyle(
            color: Colors.white,
            fontSize: 26,
            fontWeight: FontWeight.w700,
            shadows: [
              Shadow(color: PlayfulColors.outline, offset: Offset(0, 2)),
              Shadow(color: PlayfulColors.outline, offset: Offset(1.5, 0)),
              Shadow(color: PlayfulColors.outline, offset: Offset(-1.5, 0)),
              Shadow(color: PlayfulColors.outline, offset: Offset(0, -1.5)),
            ],
          )
        : const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          );

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: playful ? 14 : 12,
        ),
        decoration: decoration,
        child: playful
            ? Column(
                children: [
                  picture,
                  const SizedBox(height: 6),
                  Text(title, style: titleStyle),
                ],
              )
            : Row(
                children: [
                  SizedBox(width: 56, child: picture),
                  const SizedBox(width: 16),
                  Expanded(child: Text(title, style: titleStyle)),
                  const GlifoIcon(Glifo.siguiente, color: AppColors.gold),
                ],
              ),
      ),
    );
  }
}
