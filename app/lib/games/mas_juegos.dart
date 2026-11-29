import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/modules/game_module.dart';
import '../core/profile/age_group.dart';
import '../features/stop_games/games/bloques_game.dart';
import '../features/stop_games/games/game_common.dart';
import '../features/stop_games/games/honda_game.dart';
import '../features/stop_games/games/oveja_game.dart';
import '../features/stop_games/games/toca_game.dart';
import 'minigame_shell.dart';

/// 0: 3 a 6 años · 1: 7 a 11 · 2: jóvenes · 3: adultos.
int gameLevel(AgeGroup a) => switch (a) {
  AgeGroup.kids3to6 => 0,
  AgeGroup.kids7to11 => 1,
  AgeGroup.teens12to17 => 2,
  AgeGroup.adults => 3,
};

/// Minijuego simple: se juega dentro del marco común (gasta una Lámpara y da
/// unos Pasos al final).
class SimpleGameModule extends GameModule {
  const SimpleGameModule({
    required this.id,
    required this.displayName,
    required this.description,
    required this.build,
    this.ages = const {
      AgeGroup.kids3to6,
      AgeGroup.kids7to11,
      AgeGroup.teens12to17,
      AgeGroup.adults,
    },
  });

  @override
  final String id;
  @override
  final String displayName;
  final String description;
  final Set<AgeGroup> ages;
  final Widget Function(int level, GameFinished onFinish) build;

  @override
  String get iconAsset => 'icono-memoria.svg';

  @override
  Set<AgeGroup> get supportedAgeGroups => ages;

  @override
  Widget buildScreen(
    BuildContext context, {
    Map<String, dynamic> config = const {},
  }) {
    final level = gameLevel(AppScope.of(context).ageGroup);
    return MinigameShell(
      title: displayName,
      description: description,
      builder: (context, onFinish) => build(level, onFinish),
    );
  }
}

final masJuegos = <GameModule>[
  SimpleGameModule(
    id: 'bloques',
    displayName: 'Bloques del templo',
    description:
        'Acomoda las piedras para completar filas. Toca para girar, desliza '
        'para mover y hacia abajo para soltar. ¡Cada vez caen más rápido!',
    build: (l, f) => BloquesGame(level: l, onFinish: f),
  ),
  SimpleGameModule(
    id: 'honda',
    displayName: 'La honda de David',
    description:
        'Mueve la honda con el dedo para que la piedrita rebote y rompa todos '
        'los ladrillos. Tienes 3 corazones.',
    build: (l, f) => HondaGame(level: l, onFinish: f),
  ),
  SimpleGameModule(
    id: 'zorritos',
    displayName: 'Toca rápido',
    description:
        '«Atrapen a las zorras pequeñas que echan a perder las viñas» '
        '(Cantares 2:15). Toca los zorritos, pero no a las ovejas.',
    build: (l, f) => TocaGame(level: l, onFinish: f),
  ),
  SimpleGameModule(
    id: 'oveja_perdida',
    displayName: 'La oveja perdida',
    description:
        'Guía al pastor y junta las ovejitas perdidas (Lucas 15). Desliza o '
        'usa las flechas. ¡No choques con los bordes ni con tu rebaño!',
    build: (l, f) => OvejaGame(level: l, onFinish: f),
  ),
];
