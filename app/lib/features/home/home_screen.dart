import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/modules/game_registry.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/game_card.dart';
import '../achievements/achievements_screen.dart';
import '../mascot/mascot_avatar.dart';
import '../settings/settings_screen.dart';

/// Pantalla principal: el personaje del jugador y los juegos disponibles para
/// su rango de edad (solo los activos en el servidor). Colorida para niños,
/// minimalista para jóvenes y adultos.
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
      if (mounted && _mood == MascotMood.greeting) {
        setState(() => _mood = MascotMood.idle);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final mascot = state.mascot!;
    final config = state.config;
    final games = GameRegistry.available(
      config: config,
      ageGroup: state.ageGroup,
    );
    final playful = AppStyleData.of(context).isPlayful;

    // El botón atrás del teléfono vuelve a la portada en lugar de cerrar la app.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) state.backToCover();
      },
      child: Scaffold(
        body: AppBackground(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  _TopBar(
                    steps: '${state.balance} ${config.currency.name}',
                    onSettings: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SettingsScreen(state: state),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: GestureDetector(
                      onTap: () => setState(() => _mood = MascotMood.happy),
                      child: MascotAvatar(
                        characterId: mascot.characterId,
                        mood: _mood,
                        talking: _talking,
                        size: box.maxWidth * 0.5,
                      ),
                    ),
                  ),
                  Center(
                    child: _NameTag(name: mascot.name, playful: playful),
                  ),
                  const SizedBox(height: 16),
                  AppButton(
                    label: 'Mis logros',
                    color: PlayfulColors.purple,
                    compact: true,
                    icon: const Icon(Icons.emoji_events_rounded),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AchievementsScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (games.isNotEmpty) ...[
                    Text(
                      playful ? 'MINIJUEGOS' : 'Juegos',
                      textAlign: playful ? TextAlign.center : TextAlign.start,
                      style: TextStyle(
                        fontSize: playful ? 26 : 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: playful ? 1.5 : 0.3,
                        color: playful
                            ? PlayfulColors.outline
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  for (final (i, game) in games.indexed) ...[
                    GameCard(
                      title: game.displayName,
                      color:
                          PlayfulColors.cycle[i % PlayfulColors.cycle.length],
                      picture: MascotAvatar(
                        characterId: mascot.characterId,
                        mood: game.cardMood,
                        size: playful ? 90 : 48,
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) => game.buildScreen(
                            context,
                            config: config.games[game.id]?.config ?? const {},
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  // Prueba de expresiones (temporal, para ver todas las animaciones).
                  Card(
                    child: ExpansionTile(
                      title: const Text('Probar expresiones'),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [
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
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Barra superior: Pasos a la izquierda, ajustes a la derecha.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.steps, required this.onSettings});

  final String steps;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final pill = BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(30),
      border: Border.all(
        color: playful ? PlayfulColors.outline : AppColors.goldSoft,
        width: playful ? 3 : 1,
      ),
    );
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: pill,
          child: Row(
            children: [
              const Icon(
                Icons.directions_walk,
                color: AppColors.gold,
                size: 22,
              ),
              const SizedBox(width: 6),
              Text(
                steps,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        Material(
          color: playful ? PlayfulColors.blue : Colors.white,
          shape: CircleBorder(
            side: BorderSide(
              color: playful ? PlayfulColors.outline : AppColors.goldSoft,
              width: playful ? 3 : 1,
            ),
          ),
          child: IconButton(
            tooltip: 'Ajustes',
            icon: Icon(
              Icons.settings_outlined,
              color: playful ? Colors.white : AppColors.gold,
            ),
            onPressed: onSettings,
          ),
        ),
      ],
    );
  }
}

class _NameTag extends StatelessWidget {
  const _NameTag({required this.name, required this.playful});

  final String name;
  final bool playful;

  @override
  Widget build(BuildContext context) {
    if (!playful) {
      return Text(
        name,
        style: Theme.of(context).textTheme.headlineSmall
            ?.copyWith(fontWeight: FontWeight.w600),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: PlayfulColors.outline, width: 3),
      ),
      child: Text(
        name,
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: PlayfulColors.outline,
        ),
      ),
    );
  }
}
