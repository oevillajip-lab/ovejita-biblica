import 'package:material_ui/material_ui.dart';

import 'core/app_state.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/welcome_screen.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/onboarding_screen.dart';

/// Raíz de la app. Muestra bienvenida, creación de la ovejita o inicio según
/// el estado del jugador, y aplica el estilo de su rango de edad.
class OvejitaApp extends StatelessWidget {
  const OvejitaApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return MaterialApp(
          title: 'Ovejita Bíblica',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.forAgeGroup(state.ageGroup),
          home: switch (state.stage) {
            AppStage.loading => const Scaffold(body: Center(child: CircularProgressIndicator())),
            AppStage.signedOut => WelcomeScreen(state: state),
            AppStage.onboarding => OnboardingScreen(state: state),
            AppStage.ready => HomeScreen(state: state),
          },
        );
      },
    );
  }
}
