import 'package:material_ui/material_ui.dart';

import '../guias/boton_ayuda.dart';
import '../theme/app_colors.dart';
import '../theme/app_style.dart';
import '../interfaz/boton_servidor.dart';
import '../interfaz/interfaz.dart';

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

  final IconData icon;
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
      child: BotonServidor(
        id: 'ui.nav_buttons.boton',
        child: IconButton(
          tooltip: tooltip,
          iconSize: playful ? 28 : 24,
          icon: Icon(icon, color: playful ? Colors.white : AppColors.gold),
          onPressed: onPressed,
        ),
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
            icon: Icons.arrow_back_rounded,
            tooltip: Interfaz.t('ui.nav_buttons.atras', 'Atrás'),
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
          // El «?» de la ayuda de esta pantalla (si tiene).
          if (AyudaLugar.de(context) case final clave?) ...[
            BotonAyuda(clave: clave),
            const SizedBox(width: 8),
          ],
          if (trailing != null)
            trailing!
          else if (showHome)
            RoundIconButton(
              icon: Icons.home_rounded,
              tooltip: Interfaz.t('ui.nav_buttons.inicio', 'Inicio'),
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
