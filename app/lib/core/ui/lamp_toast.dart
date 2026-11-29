import 'package:material_ui/material_ui.dart';

import 'dart:math' as math;

import '../../features/bible/bible_reader_screen.dart';
import '../../features/bible/bible_repository.dart';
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
        ? () => reads
              ? openSuggestedChapter(context)
              : Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const StoryWatchScreen(),
                  ),
                )
        : null,
  );
}

/// Abre directamente un capítulo sugerido al azar (con su temporizador de
/// lectura), en lugar de la lista de libros.
Future<void> openSuggestedChapter(BuildContext context) async {
  final repo = BibleRepository();
  final books = await repo.books();
  if (books.isEmpty || !context.mounted) return;
  final rnd = math.Random();
  // Preferimos libros con historias (Génesis a Ester, evangelios y Hechos).
  final good = books.where((b) => b.chapters > 0).toList();
  final book = good[rnd.nextInt(good.length)];
  final chapter = 1 + rnd.nextInt(book.chapters);
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          BibleReaderScreen(repository: repo, book: book, chapter: chapter),
    ),
  );
}
