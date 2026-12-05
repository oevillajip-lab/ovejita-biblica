import 'package:material_ui/material_ui.dart';

import '../../core/mascot/mascot_mood.dart';
import '../../core/modules/game_module.dart';
import '../../core/profile/age_group.dart';
import 'rompecabezas_screen.dart';
import '../../core/interfaz/interfaz.dart';

/// Rompecabezas con las ilustraciones de las zonas del mapa.
class RompecabezasModule extends GameModule {
  const RompecabezasModule();

  @override
  String get id => 'rompecabezas';

  @override
  String get displayName => Interfaz.t(
    'rompecabezas.rompecabezas_module.rompecabezas',
    'Rompecabezas',
  );

  @override
  String get iconAsset => 'icono-rompecabezas.svg';

  @override
  MascotMood get cardMood => MascotMood.thinking;

  @override
  Set<AgeGroup> get supportedAgeGroups => AgeGroup.values.toSet();

  @override
  Widget buildScreen(
    BuildContext context, {
    Map<String, dynamic> config = const {},
  }) => const RompecabezasScreen();
}
