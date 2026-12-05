import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../mascot/mascot_mood.dart';
import '../theme/app_colors.dart';
import '../theme/app_style.dart';
import '../../features/mascot/mascot_avatar.dart';
import 'app_button.dart';
import 'economy_icons.dart';
import '../sound/sonidos.dart';
import '../interfaz/interfaz.dart';

/// Fila de premios: "+25 Pasos  +2 Espigas  +1 Talento". Solo muestra los
/// que son mayores que cero. Texto oscuro: va siempre sobre fondo claro.
class RewardRow extends StatelessWidget {
  const RewardRow({
    super.key,
    this.steps = 0,
    this.espigas = 0,
    this.talentos = 0,
    this.lamps = 0,
    this.size = 18,
    this.alignment = MainAxisAlignment.start,
  });

  final int steps;
  final int espigas;
  final int talentos;
  final int lamps;
  final double size;
  final MainAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final names = AppScope.of(context).config.economy;
    Widget item(Widget icon, int n, String name) => Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(width: 4),
          Text(
            '+$n $name',
            style: TextStyle(
              fontSize: size * 0.85,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
    return Wrap(
      alignment: alignment == MainAxisAlignment.center
          ? WrapAlignment.center
          : WrapAlignment.start,
      runSpacing: 4,
      children: [
        if (steps > 0) item(PasosIcon(size: size), steps, names.steps),
        if (espigas > 0) item(EspigaIcon(size: size), espigas, names.food),
        if (talentos > 0) item(TalentoIcon(size: size), talentos, names.coins),
        if (lamps > 0)
          item(
            LamparaIcon(size: size * 1.2),
            lamps,
            lamps == 1
                ? Interfaz.t('ui.rewards.lampara', 'Lámpara')
                : Interfaz.t('ui.rewards.lamparas', 'Lámparas'),
          ),
      ],
    );
  }
}

/// Festejo de subir de nivel: "¡Ahora eres Peregrino!".
Future<void> showLevelUp(BuildContext context, int level) {
  unawaited(Sonidos.instance.tocar('nivel'));
  final state = AppScope.of(context);
  final name = state.config.economy.levelName(level);
  final characterId = state.mascot?.characterId ?? 'ovejita';
  final playful = AppStyleData.of(context).isPlayful;
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MascotAvatar(
              characterId: characterId,
              mood: MascotMood.celebrating,
              size: 160,
            ),
            Text(
              Interfaz.f(
                'ui.rewards.subiste_al_nivel',
                '¡Subiste al nivel {1}!',
                [level],
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              Interfaz.f('ui.rewards.ahora_eres', 'Ahora eres {1}', [name]),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 20),
            AppButton(
              id: 'ui.rewards.genial',
              label: Interfaz.t('ui.rewards.genial_2', '¡Genial!'),
              color: PlayfulColors.green,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}
