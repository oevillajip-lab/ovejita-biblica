import 'package:material_ui/material_ui.dart';

import 'core/config/remote_config.dart';
import 'core/profile/age_group.dart';
import 'core/theme/app_theme.dart';
import 'features/home/home_screen.dart';

/// Raíz de la app. El tema depende del rango de edad del perfil.
class OvejitaApp extends StatelessWidget {
  const OvejitaApp({super.key, required this.config});

  final RemoteConfig config;

  @override
  Widget build(BuildContext context) {
    // Hasta tener registro y perfil, se usa el perfil infantil para probar.
    const ageGroup = AgeGroup.kids3to6;

    return MaterialApp(
      title: 'Ovejita Bíblica',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.forAgeGroup(ageGroup),
      home: HomeScreen(config: config, ageGroup: ageGroup),
    );
  }
}
