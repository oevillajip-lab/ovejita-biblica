import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app_scope.dart';
import 'core/app_state.dart';
import 'core/config/env.dart';
import 'core/config/remote_config.dart';
import 'core/profile/age_group.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/welcome_screen.dart';
import 'features/cover/cover_screen.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/onboarding_screen.dart';

/// Raíz de la app "Ovi: aventura bíblica".
///
/// Muestra la portada mientras se conecta; después, según el jugador:
/// bienvenida (sin sesión), creación del personaje o inicio. Aplica el estilo
/// de su rango de edad.
class OviApp extends StatefulWidget {
  const OviApp({super.key});

  @override
  State<OviApp> createState() => _OviAppState();
}

class _OviAppState extends State<OviApp> {
  AppState? _state;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabasePublishableKey,
    );
    final client = Supabase.instance.client;
    final config = await RemoteConfigService(client).load();
    final state = AppState(client: client, config: config);
    await state.start();
    if (mounted) setState(() => _state = state);
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    if (state == null) {
      return MaterialApp(
        title: 'Ovi',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.forAgeGroup(AgeGroup.kids7to11),
        home: const CoverScreen(state: null),
      );
    }
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => MaterialApp(
        title: 'Ovi',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.forAgeGroup(state.ageGroup),
        builder: (context, child) => AppScope(state: state, child: child!),
        home: !state.coverDone || state.stage == AppStage.loading
            ? CoverScreen(state: state)
            : switch (state.stage) {
                AppStage.signedOut => WelcomeScreen(state: state),
                AppStage.onboarding => OnboardingScreen(state: state),
                _ => HomeScreen(state: state),
              },
      ),
    );
  }
}
