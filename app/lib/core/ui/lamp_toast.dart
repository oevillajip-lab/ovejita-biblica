import 'package:material_ui/material_ui.dart';

import '../../features/bible/lectura_lampara_screen.dart';
import '../../features/story/story_watch_screen.dart';
import '../app_scope.dart';
import 'economy_icons.dart';
import 'game_dialog.dart';
import '../interfaz/pantalla_servidor.dart';
import '../interfaz/interfaz.dart';

/// Avisa por qué no se pudo empezar a jugar. Si faltan Lámparas, ofrece
/// ganar una ahí mismo: desde 12 años, leer un capítulo al azar con
/// temporizador; hasta 11, mirar una historia contada por su ovejita.
void showPlayError(BuildContext context, String message) {
  final app = AppScope.of(context);
  if (!app.lastPlayNoLamps) {
    showGameToast(context, message);
    return;
  }
  final lee = app.ageGroup.leeBiblia;
  final wait = app.nextLampIn;
  final minutes = wait == null ? 0 : (wait.inSeconds / 60).ceil();
  final canEarn = !app.bibleReadToday;
  showGameToast(
    context,
    canEarn
        ? (lee
              ? Interfaz.f(
                  'ui.lamp_toast.sin_lamparas_la_proxima_se_enciende',
                  'Sin Lámparas. La próxima se enciende en {1} min, o gana una leyendo un capítulo.',
                  [minutes],
                )
              : Interfaz.t(
                  'ui.lamp_toast.sin_lamparas_mira_una_historia_y',
                  'Sin Lámparas. ¡Mira una historia y gana una!',
                ))
        : Interfaz.f(
            'ui.lamp_toast.sin_lamparas_la_proxima_se_enciende_2',
            'Sin Lámparas. La próxima se enciende en {1} min.',
            [minutes],
          ),
    icon: const LamparaIcon(size: 36, lit: false),
    actionLabel: canEarn
        ? (lee
              ? Interfaz.t('ui.lamp_toast.leer', 'Leer')
              : Interfaz.t('ui.lamp_toast.ver_historia', 'Ver historia'))
        : null,
    onAction: canEarn
        ? () => Navigator.of(context).push(
            RutaServidor<void>(
              builder: (_) =>
                  lee ? const LecturaLamparaScreen() : const StoryWatchScreen(),
            ),
          )
        : null,
  );
}
