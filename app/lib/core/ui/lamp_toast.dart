import 'package:material_ui/material_ui.dart';

import '../../features/bible/lectura_lampara_screen.dart';
import '../../features/story/story_watch_screen.dart';
import '../app_scope.dart';
import 'economy_icons.dart';
import 'game_dialog.dart';
import '../interfaz/pantalla_servidor.dart';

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
              ? 'Sin Lámparas. La próxima se enciende en $minutes min, o gana una leyendo un capítulo.'
              : 'Sin Lámparas. ¡Mira una historia y gana una!')
        : 'Sin Lámparas. La próxima se enciende en $minutes min.',
    icon: const LamparaIcon(size: 36, lit: false),
    actionLabel: canEarn ? (lee ? 'Leer' : 'Ver historia') : null,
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
