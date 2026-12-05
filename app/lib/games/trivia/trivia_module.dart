import 'package:material_ui/material_ui.dart';

import '../../core/mascot/mascot_mood.dart';
import '../../core/modules/game_module.dart';
import '../../core/profile/age_group.dart';
import 'trivia_screen.dart';
import '../../core/interfaz/interfaz.dart';

/// Trivia bíblica: rondas de preguntas con 4 opciones. Las preguntas, la
/// respuesta correcta y los Pasos los maneja el servidor.
///
/// `config` (tabla games): `round_size` (por defecto 5) y `seconds`
/// (segundos por pregunta para jóvenes y adultos; 0 = sin reloj).
class TriviaModule extends GameModule {
  const TriviaModule();

  @override
  String get id => 'trivia';

  @override
  String get displayName =>
      Interfaz.t('trivia.trivia_module.trivia_biblica', 'Trivia bíblica');

  @override
  String get iconAsset => 'icono-trivia.svg';

  @override
  MascotMood get cardMood => MascotMood.thinking;

  @override
  Set<AgeGroup> get supportedAgeGroups => const {
    AgeGroup.kids7to11,
    AgeGroup.teens12to17,
    AgeGroup.adults,
  };

  @override
  Widget buildScreen(
    BuildContext context, {
    Map<String, dynamic> config = const {},
  }) {
    return TriviaScreen(
      roundSize: (config['round_size'] as num?)?.toInt() ?? 5,
      adultSeconds: (config['seconds'] as num?)?.toInt() ?? 20,
    );
  }
}
