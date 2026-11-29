import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/ui/app_background.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_button.dart';
import '../settings/settings_screen.dart';

/// Portada del juego: escena animada, el logo de Ovi y JUGAR.
/// Se ve apenas se abre la app; mientras se conecta, JUGAR muestra "cargando".
class CoverScreen extends StatelessWidget {
  const CoverScreen({super.key, required this.state});

  /// null mientras la app se está conectando.
  final AppState? state;

  @override
  Widget build(BuildContext context) {
    final st = state;
    final ready = st != null && st.stage != AppStage.loading;

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
              child: Column(
                children: [
                  SizedBox(height: box.maxHeight * 0.03),
                  // Logo del juego. Un brillo blanco detrás lo hace legible
                  // también de noche, con el cielo oscuro.
                  Expanded(
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        gradient: RadialGradient(
                          radius: 0.62,
                          colors: [
                            Color(0xEEFFFFFF),
                            Color(0x99FFFFFF),
                            Color(0x00FFFFFF),
                          ],
                          stops: [0.0, 0.6, 1.0],
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Image.asset(
                          'assets/branding/logo.png',
                          fit: BoxFit.contain,
                          semanticLabel: 'Ovi: aventura bíblica',
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: box.maxHeight * 0.04),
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
