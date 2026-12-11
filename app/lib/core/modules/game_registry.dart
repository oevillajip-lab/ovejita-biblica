import '../config/remote_config.dart';
import '../profile/age_group.dart';
import 'game_module.dart';

import '../../games/mas_juegos.dart';
import '../../games/memoria/memoria_module.dart';
import '../../games/rompecabezas/rompecabezas_module.dart';
import '../../games/trivia/trivia_module.dart';
import '../../games/web/juego_web.dart';

/// Lista de minijuegos incluidos en la app.
///
/// Para agregar un juego: crear su carpeta en lib/games/ y sumar una línea aquí.
/// Para apagarlo sin publicar versión: `enabled = false` en la tabla `games`.
class GameRegistry {
  GameRegistry._();

  static List<GameModule> get all => [
    const MemoriaModule(),
    const RompecabezasModule(),
    const TriviaModule(),
    ...masJuegos,
  ];

  /// Los de la app y los juegos web del servidor. Un juego web con el mismo
  /// id que uno de la app lo reemplaza (mismo nivel, récord y ranking): así
  /// se pasa un juego a HTML sin compilar.
  static List<GameModule> todos(RemoteConfig config) {
    final web = juegosWeb(config);
    final ids = {for (final w in web) w.id};
    return [...all.where((g) => !ids.contains(g.id)), ...web];
  }

  /// Juegos que el jugador puede ver: registrados en el código, activos en el
  /// servidor y pensados para su rango de edad. Ordenados según el servidor.
  static List<GameModule> available({
    required RemoteConfig config,
    required AgeGroup ageGroup,
  }) {
    final visible = todos(config).where((game) {
      final remote = config.games[game.id];
      if (remote == null || !remote.enabled || !remote.enFecha) return false;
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

  /// Juegos que todavía no están en la app y el servidor anuncia como
  /// «Próximamente» (con nombre y portada del servidor), para su edad.
  static List<RemoteGameEntry> proximos({
    required RemoteConfig config,
    required AgeGroup ageGroup,
  }) {
    final registrados = {for (final g in todos(config)) g.id};
    return [
      for (final r in config.games.values)
        if (r.enabled &&
            r.proximamente &&
            r.nombre != null &&
            !registrados.contains(r.id) &&
            (r.ageGroups.isEmpty || r.ageGroups.contains(ageGroup)))
          r,
    ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }
}
