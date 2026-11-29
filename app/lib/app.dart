import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app_scope.dart';
import 'core/app_state.dart';
import 'core/config/env.dart';
import 'core/config/remote_config.dart';
import 'core/profile/age_group.dart';
import 'core/settings/app_preferences.dart';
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
    final results = await Future.wait([
      RemoteConfigService(client).load(),
      AppPreferences.load(),
    ]);
    final state = AppState(
      client: client,
      config: results[0] as RemoteConfig,
      preferences: results[1] as AppPreferences,
    );
    await state.start();
    if (mounted) setState(() => _state = state);
  }

  /// Mientras se conecta no hay estado; este aviso vacío ocupa su lugar para
  /// que el árbol de widgets sea siempre el mismo y la animación de la
  /// portada no se reinicie al terminar de conectar.
  final _idle = ValueNotifier<int>(0);

  @override
  void dispose() {
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    return ListenableBuilder(
      listenable: state ?? _idle,
      builder: (context, _) => MaterialApp(
        title: 'OVI: AB',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.forAgeGroup(state?.ageGroup ?? AgeGroup.kids7to11),
        builder: (context, child) => AppScope(state: state, child: child!),
        home:
            state == null || !state.coverDone || state.stage == AppStage.loading
            ? CoverScreen(key: const ValueKey('portada'), state: state)
            : switch (state.stage) {
                AppStage.signedOut => WelcomeScreen(state: state),
                AppStage.onboarding => OnboardingScreen(state: state),
                _ => HomeScreen(state: state),
              },
      ),
    );
  }
}
