import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/modules/game_registry.dart';
import '../../core/theme/app_colors.dart';
import '../mascot/mascot_avatar.dart';
import '../settings/settings_screen.dart';

/// Pantalla principal: la ovejita del jugador y los juegos disponibles para
/// su rango de edad (solo los que están activos en el servidor).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final mascot = state.mascot!;
    final config = state.config;
    final games = GameRegistry.available(config: config, ageGroup: state.ageGroup);
    final skinHex = state.mainCharacter?.skinTones[mascot.skinTone] ?? '#C99A6E';
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.settings_outlined),
          tooltip: 'Ajustes',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => SettingsScreen(state: state)),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '0 ${config.currency.name}',
                style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(child: MascotAvatar(skinColor: colorFromHex(skinHex), size: 170)),
          const SizedBox(height: 12),
          Center(
            child: Text(mascot.name, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 32),
          for (final game in games) ...[
            OutlinedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => game.buildScreen(
                    context,
                    config: config.games[game.id]?.config ?? const {},
                  ),
                ),
              ),
              child: Text(game.displayName),
            ),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}
