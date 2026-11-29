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
    required this.accessorySlots,
    required this.hasEyelashes,
    required this.hasCheeks,
    required this.hasEyebrows,
  });

  final String id;
  final String name;

  /// Archivo de animación dentro de la carpeta del personaje (p. ej. ovejita.riv).
  final String animationFile;

  /// Estados de ánimo disponibles: idle, happy, sad, eating, sleeping...
  final List<String> moods;

  /// Espacios para accesorios: cabeza, ojos, cuello, cuerpo, patas, mano.
  final List<String> accessorySlots;

  /// Rasgos que cambian entre variantes (la ovejita tiene pestañas y
  /// mejillas; el ovejito tiene cejas).
  final bool hasEyelashes;
  final bool hasCheeks;
  final bool hasEyebrows;

  String get folder => 'assets/characters/$id';

  factory CharacterDefinition.fromJson(Map<String, dynamic> json) {
    List<String> list(String key) =>
        (json[key] as List<dynamic>? ?? const []).cast<String>();
    return CharacterDefinition(
      id: json['id'] as String,
      name: json['name'] as String,
      animationFile: json['animation_file'] as String,
      moods: list('moods'),
      accessorySlots: list('accessory_slots'),
      hasEyelashes:
          (json['features'] as Map<String, dynamic>?)?['eyelashes'] == true,
      hasCheeks: (json['features'] as Map<String, dynamic>?)?['cheeks'] == true,
      hasEyebrows:
          (json['features'] as Map<String, dynamic>?)?['eyebrows'] == true,
    );
  }
}
