import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/modules/game_module.dart';
import '../core/profile/age_group.dart';
import '../core/ui/economy_icons.dart';
import '../core/ui/game_dialog.dart';
import 'bloques/bloques_game.dart';
import 'figura/figura_game.dart';
import 'encuentra/encuentra_game.dart';
import 'comun/game_kit.dart';
import 'honda/honda_game.dart';
import 'laberinto/laberinto_game.dart';
import 'rebano/rebano_game.dart';
import 'salta/salta_game.dart';
import 'viajera/viajera_game.dart';
import 'comun/minigame_shell.dart';
import '../core/app_state.dart';
import '../core/interfaz/boton_servidor.dart';

/// 0: 3 a 6 años · 1: 7 a 11 · 2: jóvenes · 3: adultos.
int gameLevel(AgeGroup a) => switch (a) {
  AgeGroup.kids3to6 => 0,
  AgeGroup.kids7to11 => 1,
  AgeGroup.teens12to17 => 2,
  AgeGroup.adults => 3,
};

/// Minijuego con niveles sin fin guardados en el servidor.
class LevelGameModule extends GameModule {
  const LevelGameModule({
    required this.id,
    required this.displayName,
    required this.description,
    required this.build,
    this.cover,
    this.shop = false,
  });

  @override
  final String id;
  @override
  final String displayName;
  final String description;

  /// Dibujo de la tarjeta (en assets/juegos).
  final String? cover;
  final bool shop;
  final Widget Function(int ageLevel, GameRun run) build;

  @override
  String get iconAsset => 'icono-memoria.svg';

  @override
  Set<AgeGroup> get supportedAgeGroups => AgeGroup.values.toSet();

  @override
  Widget buildScreen(
    BuildContext context, {
    Map<String, dynamic> config = const {},
  }) {
    final age = gameLevel(AppScope.of(context).ageGroup);
    return MinigameShell(
      title: displayName,
      description: description,
      gameId: id,
      shop: shop ? _StoneShop(game: id) : null,
      runBuilder: (context, run) => build(age, run),
    );
  }
}

/// Tienda de la honda: piedra más grande y fuerte, pagando Talentos.
class _StoneShop extends StatefulWidget {
  const _StoneShop({required this.game});
  final String game;

  @override
  State<_StoneShop> createState() => _StoneShopState();
}

class _StoneShopState extends State<_StoneShop> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final tier = app.minigameUpgrades(widget.game)['piedra'] ?? 0;
    final prices =
        ((app.minigameShop[widget.game] as Map?)?['piedra'] as List?) ??
        const [];
    final maxed = tier >= prices.length;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xF2FFFBF0),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF5D4037), width: 2),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: SizedBox(
                width: 22.0 + tier * 6,
                height: 22.0 + tier * 6,
                child: spr('ovi-piedra', dir: 'assets/juegos/honda'),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              maxed
                  ? 'Piedra al máximo (nivel $tier)'
                  : 'Piedra nivel $tier → ${tier + 1}\nMás grande y rompe más.',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Color(0xFF3E2723),
              ),
            ),
          ),
          if (!maxed)
            BotonServidor(
              id: 'games.mas_juegos.boton',
              child: FilledButton(
                onPressed: _busy
                    ? null
                    : () async {
                        setState(() => _busy = true);
                        final err = await app.buyUpgrade(widget.game, 'piedra');
                        if (!mounted) return;
                        setState(() => _busy = false);
                        showGameToast(
                          this.context,
                          err ?? '¡Tu piedra es más fuerte!',
                        );
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFF9A825),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${prices[tier]}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF3E2723),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const TalentoIcon(size: 20),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

final masJuegos = <GameModule>[
  LevelGameModule(
    id: 'honda',
    displayName: 'La honda de David',
    cover: 'iconos/honda.png',
    description:
        'Derriba a Goliat con tu honda. Mejora tu piedra con Talentos.',
    shop: true,
    build: (a, run) => HondaGame(
      level: a,
      startLevel: run.level,
      stoneTier: run.upgrades['piedra'] ?? 0,
      lampara: run.lampara,
      onFinish: (_) {},
      onRun: run.finish,
    ),
  ),
  LevelGameModule(
    id: 'figura',
    cover: 'iconos/figura.png',
    displayName: 'Arma la figura',
    description:
        'Las piezas pasan rápido: toca justo y arma personajes y animales.',
    build: (a, run) =>
        FiguraGame(ageLevel: a, startLevel: run.level, onRun: run.finish),
  ),
  LevelGameModule(
    id: 'rebano',
    cover: 'iconos/rebano.png',
    displayName: 'Junta tu rebaño',
    description: 'Busca a las ovejas perdidas y llévalas al corral.',
    build: (a, run) => RebanoGame(
      ageLevel: a,
      startLevel: run.level,
      onRun: run.finish,
      lampara: run.lampara,
    ),
  ),
  LevelGameModule(
    id: 'viajera',
    cover: 'iconos/viajera.png',
    displayName: 'La ovejita viajera',
    description: 'Salta pozos, tunas y zorritos hasta la carpa del pastor.',
    build: (a, run) =>
        ViajeraGame(ageLevel: a, startLevel: run.level, onRun: run.finish),
  ),
  LevelGameModule(
    id: 'salta',
    cover: 'iconos/salta.png',
    displayName: '¡Salta!',
    description: 'Sube de nube en nube hasta la cima del monte.',
    build: (a, run) =>
        SaltaGame(ageLevel: a, startLevel: run.level, onRun: run.finish),
  ),
  LevelGameModule(
    id: 'bloques',
    cover: 'iconos/bloques.png',
    displayName: 'Bloques del templo',
    description: 'Acomoda las piedras y levanta el muro de Nehemías.',
    build: (a, run) => BloquesGame(
      level: a,
      startLevel: run.level,
      showIntro: true,
      onFinish: (_) {},
      onRun: run.finish,
    ),
  ),
  LevelGameModule(
    id: 'encuentra',
    cover: 'iconos/encuentra.png',
    displayName: '¿Dónde está la ovejita?',
    description: 'Busca a tu ovejita escondida en cada escena.',
    build: (a, run) =>
        EncuentraGame(ageLevel: a, startLevel: run.level, onRun: run.finish),
  ),
  LevelGameModule(
    id: 'laberinto',
    cover: 'iconos/laberinto.png',
    displayName: 'El laberinto',
    description: 'Sal de Egipto antes de que te alcance el carro.',
    build: (a, run) =>
        LaberintoGame(ageLevel: a, startLevel: run.level, onRun: run.finish),
  ),
];
