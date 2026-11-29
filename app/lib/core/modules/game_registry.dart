import '../config/remote_config.dart';
import '../profile/age_group.dart';
import 'game_module.dart';

import '../../games/mas_juegos.dart';
import '../../games/memoria/memoria_module.dart';
import '../../games/rompecabezas/rompecabezas_module.dart';
import '../../games/trivia/trivia_module.dart';

/// Lista de minijuegos incluidos en la app.
///
/// Para agregar un juego: crear su carpeta en lib/games/ y sumar una línea aquí.
/// Para apagarlo sin publicar versión: `enabled = false` en la tabla `games`.
class GameRegistry {
  GameRegistry._();

  static final List<GameModule> all = [
    const MemoriaModule(),
    const RompecabezasModule(),
    const TriviaModule(),
    ...masJuegos,
  ];

  /// Juegos que el jugador puede ver: registrados en el código, activos en el
  /// servidor y pensados para su rango de edad. Ordenados según el servidor.
  static List<GameModule> available({
    required RemoteConfig config,
    required AgeGroup ageGroup,
  }) {
    final visible = all.where((game) {
      final remote = config.games[game.id];
      if (remote == null || !remote.enabled) return false;
      final ages = remote.ageGroups.isNotEmpty
          ? remote.ageGroups
          : game.supportedAgeGroups;
      return ages.contains(ageGroup);
    }).toList();

    visible.sort(
      (a, b) => config.games[a.id]!.sortOrder.compareTo(
        config.games[b.id]!.sortOrder,
      ),
    );
    return visible;
  }
}
