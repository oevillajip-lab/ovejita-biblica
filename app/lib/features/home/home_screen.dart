import 'package:material_ui/material_ui.dart';

import '../../core/config/remote_config.dart';
import '../../core/modules/game_registry.dart';
import '../../core/profile/age_group.dart';
import '../../core/theme/app_colors.dart';

/// Pantalla principal. Muestra solo los juegos activos en el servidor y
/// pensados para el rango de edad del jugador.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.config, required this.ageGroup});

  final RemoteConfig config;
  final AgeGroup ageGroup;

  @override
  Widget build(BuildContext context) {
    final games = GameRegistry.available(config: config, ageGroup: ageGroup);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ovejita Bíblica'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '0 ${config.currency.name}',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ),
          ),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(24),
        itemCount: games.length,
        separatorBuilder: (_, _) => const SizedBox(height: 16),
        itemBuilder: (context, index) {
          final game = games[index];
          return OutlinedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => game.buildScreen(
                  context,
                  config: config.games[game.id]?.config ?? const {},
                ),
              ),
            ),
            child: Text(game.displayName),
          );
        },
      ),
    );
  }
}
