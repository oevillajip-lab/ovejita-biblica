import 'package:material_ui/material_ui.dart';

import '../../features/bible/bible_screen.dart';
import '../../features/story/story_watch_screen.dart';
import '../app_scope.dart';
import 'economy_icons.dart';
import 'game_dialog.dart';

/// Avisa por qué no se pudo empezar a jugar. Si faltan Lámparas, ofrece
/// ganar una: leer un capítulo (quien ya lee) o ver la historia con dibujos
/// (3 a 6 años).
void showPlayError(BuildContext context, String message) {
  final app = AppScope.of(context);
  if (!app.lastPlayNoLamps) {
    showGameToast(context, message);
    return;
  }
  final reads = app.ageGroup.readsText;
  final wait = app.nextLampIn;
  final minutes = wait == null ? 0 : (wait.inSeconds / 60).ceil();
  final canEarn = !app.bibleReadToday;
  showGameToast(
    context,
    canEarn
        ? (reads
              ? 'Sin Lámparas. La próxima se enciende en $minutes min, o gana una leyendo un capítulo.'
              : 'Sin Lámparas. ¡Mira una historia y gana una!')
        : 'Sin Lámparas. La próxima se enciende en $minutes min.',
    icon: const LamparaIcon(size: 36, lit: false),
    actionLabel: canEarn ? (reads ? 'Leer' : 'Ver') : null,
    onAction: canEarn
        ? () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  reads ? const BibleScreen() : const StoryWatchScreen(),
            ),
          )
        : null,
  );
}
