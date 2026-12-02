import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_style.dart';
import 'glifo.dart';

/// Botón redondo. Estilo colorido: círculo de color con contorno grueso
/// (como en los juegos para niños). Minimalista: ícono dorado con borde fino.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.color = PlayfulColors.blue,
  });

  final Glifo icon;
  final VoidCallback onPressed;
  final String tooltip;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Material(
      color: playful ? color : Colors.white,
      shape: CircleBorder(
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: IconButton(
        tooltip: tooltip,
        iconSize: playful ? 28 : 24,
        icon: GlifoIcon(icon, color: playful ? Colors.white : AppColors.gold),
        onPressed: onPressed,
      ),
    );
  }
}

/// Barra superior de los juegos y pantallas internas: atrás, título e inicio.
class GameTopBar extends StatelessWidget {
  const GameTopBar({
    super.key,
    this.title,
    this.showHome = true,
    this.trailing,
  });

  final String? title;
  final bool showHome;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final navigator = Navigator.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          RoundIconButton(
            icon: Glifo.atras,
            tooltip: 'Atrás',
            color: PlayfulColors.orange,
            onPressed: () => navigator.maybePop(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: title == null
                ? const SizedBox()
                : Text(
                    title!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: playful ? 26 : 20,
                      fontWeight: FontWeight.w700,
                      color: playful ? Colors.white : AppColors.textPrimary,
                      shadows: playful
                          ? const [
                              Shadow(
                                color: PlayfulColors.outline,
                                offset: Offset(0, 2),
                              ),
                              Shadow(
                                color: PlayfulColors.outline,
                                offset: Offset(1.5, 0),
                              ),
                              Shadow(
                                color: PlayfulColors.outline,
                                offset: Offset(-1.5, 0),
                              ),
                              Shadow(
                                color: PlayfulColors.outline,
                                offset: Offset(0, -1.5),
                              ),
                            ]
                          : null,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          if (trailing != null)
            trailing!
          else if (showHome)
            RoundIconButton(
              icon: Glifo.casa,
              tooltip: 'Inicio',
              color: PlayfulColors.green,
              onPressed: () => navigator.popUntil((route) => route.isFirst),
            )
          else
            const SizedBox(width: 48),
        ],
      ),
    );
  }
}
