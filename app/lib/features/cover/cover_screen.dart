import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/playful_title.dart';
import '../mascot/mascot_avatar.dart';
import '../settings/settings_screen.dart';

/// Portada del juego: escena animada, título "Ovi", los personajes y JUGAR.
/// Se ve apenas se abre la app; mientras se conecta, JUGAR muestra "cargando".
class CoverScreen extends StatelessWidget {
  const CoverScreen({super.key, required this.state});

  /// null mientras la app se está conectando.
  final AppState? state;

  @override
  Widget build(BuildContext context) {
    final st = state;
    final ready = st != null && st.stage != AppStage.loading;
    final mascot = st?.mascot;
    final playful = AppStyleData.of(context).isPlayful;

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
              child: Column(
                children: [
                  SizedBox(height: box.maxHeight * 0.05),
                  const PlayfulTitle('Ovi', size: 96),
                  Text(
                    'aventura bíblica',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: playful ? Colors.white : AppColors.textSecondary,
                      shadows: playful
                          ? const [
                              Shadow(
                                color: PlayfulColors.outline,
                                offset: Offset(0, 2),
                              ),
                              Shadow(
                                color: PlayfulColors.outline,
                                offset: Offset(1.5, 0),
                              ),
                              Shadow(
                                color: PlayfulColors.outline,
                                offset: Offset(-1.5, 0),
                              ),
                              Shadow(
                                color: PlayfulColors.outline,
                                offset: Offset(0, -1.5),
                              ),
                            ]
                          : null,
                    ),
                  ),
                  const Spacer(),
                  if (mascot != null)
                    MascotAvatar(
                      characterId: mascot.characterId,
                      mood: MascotMood.greeting,
                      size: box.maxWidth * 0.5,
                    )
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        MascotAvatar(
                          characterId: 'ovejito',
                          mood: MascotMood.greeting,
                          size: box.maxWidth * 0.38,
                        ),
                        MascotAvatar(
                          characterId: 'ovejita',
                          mood: MascotMood.happy,
                          size: box.maxWidth * 0.38,
                        ),
                      ],
                    ),
                  const Spacer(),
                  AppButton(
                    label: ready ? 'JUGAR' : 'Cargando...',
                    color: PlayfulColors.yellow,
                    busy: !ready,
                    onPressed: ready ? st.leaveCover : null,
                  ),
                  const SizedBox(height: 14),
                  if (ready && st.stage == AppStage.ready)
                    SizedBox(
                      width: 180,
                      child: AppButton(
                        label: 'Ajustes',
                        compact: true,
                        color: PlayfulColors.blue,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SettingsScreen(state: st),
                          ),
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 54),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
