import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/modules/game_registry.dart';
import '../../core/theme/app_colors.dart';
import '../mascot/mascot_avatar.dart';
import '../settings/settings_screen.dart';

/// Pantalla principal: el personaje del jugador y los juegos disponibles para
/// su rango de edad (solo los que están activos en el servidor).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.state});

  final AppState state;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  MascotMood _mood = MascotMood.greeting;
  bool _talking = false;

  @override
  void initState() {
    super.initState();
    // Saluda al entrar y luego queda tranquila.
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _mood == MascotMood.greeting) setState(() => _mood = MascotMood.idle);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final mascot = state.mascot!;
    final config = state.config;
    final games = GameRegistry.available(config: config, ageGroup: state.ageGroup);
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
          Center(
            child: GestureDetector(
              onTap: () => setState(() => _mood = MascotMood.happy),
              child: MascotAvatar(characterId: mascot.characterId, mood: _mood, talking: _talking, size: 200),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(mascot.name, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 16),
          // Prueba de expresiones (temporal, para ver todas las animaciones).
          Text('Expresiones (prueba)', style: text.labelLarge?.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mood in MascotMood.values)
                ChoiceChip(
                  label: Text(mood.label),
                  selected: _mood == mood,
                  selectedColor: AppColors.goldSoft,
                  onSelected: (_) => setState(() => _mood = mood),
                ),
              FilterChip(
                label: const Text('Hablar'),
                selected: _talking,
                selectedColor: AppColors.goldSoft,
                onSelected: (v) => setState(() => _talking = v),
              ),
            ],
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
