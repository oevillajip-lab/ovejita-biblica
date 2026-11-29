import 'package:material_ui/material_ui.dart';

import '../mascot/mascot_mood.dart';
import '../profile/age_group.dart';

/// Contrato que cumple todo minijuego.
///
/// Cada juego vive en su propia carpeta dentro de `lib/games/<id>/` y no
/// depende de otros juegos. Para que aparezca en la app tiene que estar
/// registrado en `game_registry.dart` y activo en la tabla `games` del servidor.
abstract class GameModule {
  const GameModule();

  /// Identificador único. Debe coincidir con `games.id` en Supabase.
  String get id;

  /// Nombre que ve el jugador.
  String get displayName;

  /// Ícono del menú, dentro de assets/icons/.
  String get iconAsset;

  /// Expresión del personaje en la tarjeta del menú.
  MascotMood get cardMood => MascotMood.playing;

  /// Rangos de edad para los que el juego está pensado.
  Set<AgeGroup> get supportedAgeGroups;

  /// Pantalla del juego. `config` llega del servidor (`games.config`) y permite
  /// ajustar dificultad, historia o contenido sin publicar otra versión.
  Widget buildScreen(BuildContext context, {Map<String, dynamic> config});
}
