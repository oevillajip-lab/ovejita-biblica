import 'package:material_ui/material_ui.dart';

import '../../core/modules/game_module.dart';
import '../../core/profile/age_group.dart';
import 'memoria_screen.dart';
import '../../core/interfaz/interfaz.dart';

/// Minijuego de memoria: encontrar las parejas (animales del arca,
/// personajes y sus objetos...). La historia y la cantidad de cartas llegan
/// desde el servidor en `config`.
class MemoriaModule extends GameModule {
  const MemoriaModule();

  @override
  String get id => 'memoria';

  @override
  String get displayName =>
      Interfaz.t('memoria.memoria_module.memoria', 'Memoria');

  @override
  String get iconAsset => 'icono-memoria.svg';

  @override
  Set<AgeGroup> get supportedAgeGroups => AgeGroup.values.toSet();

  @override
  Widget buildScreen(
    BuildContext context, {
    Map<String, dynamic> config = const {},
  }) {
    return MemoriaScreen(pairs: config['pairs'] as int?);
  }
}
