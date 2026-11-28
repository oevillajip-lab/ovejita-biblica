/// Ficha de un personaje. Se lee de `assets/characters/<id>/character.json`.
///
/// El personaje principal (hoy la ovejita) se elige desde la configuración
/// remota, así que cambiarlo por otro animal no requiere tocar el código,
/// siempre que el nuevo personaje tenga los mismos estados de ánimo.
class CharacterDefinition {
  const CharacterDefinition({
    required this.id,
    required this.name,
    required this.animationFile,
    required this.moods,
    required this.tintableParts,
    required this.accessorySlots,
    required this.skinTones,
  });

  final String id;
  final String name;

  /// Archivo de animación dentro de la carpeta del personaje (p. ej. ovejita.riv).
  final String animationFile;

  /// Estados de ánimo disponibles: idle, happy, sad, eating, sleeping...
  final List<String> moods;

  /// Partes que se tiñen con el tono de piel elegido.
  final List<String> tintableParts;

  /// Espacios para accesorios: cabeza, ojos, cuello, cuerpo, patas, mano.
  final List<String> accessorySlots;

  /// Tonos de piel disponibles: id -> color en hexadecimal (#RRGGBB).
  final Map<String, String> skinTones;

  String get folder => 'assets/characters/$id';

  factory CharacterDefinition.fromJson(Map<String, dynamic> json) {
    List<String> list(String key) =>
        (json[key] as List<dynamic>? ?? const []).cast<String>();
    return CharacterDefinition(
      id: json['id'] as String,
      name: json['name'] as String,
      animationFile: json['animation_file'] as String,
      moods: list('moods'),
      tintableParts: list('tintable_parts'),
      accessorySlots: list('accessory_slots'),
      skinTones: (json['skin_tones'] as Map<String, dynamic>? ?? const {})
          .map((k, v) => MapEntry(k, v as String)),
    );
  }
}
