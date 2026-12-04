import 'package:material_ui/material_ui.dart';

import '../../core/mascot/mascot_mood.dart';
import 'puppet/sheep_puppet.dart';

/// El personaje del jugador (ovejita u ovejito), animado. Las pantallas usan
/// este widget; por dentro arma el personaje por capas con [SheepPuppet].
class MascotAvatar extends StatelessWidget {
  const MascotAvatar({
    super.key,
    this.characterId = 'ovejita',
    this.mood = MascotMood.idle,
    this.talking = false,
    this.size = 180,
    this.accessories = const {},
    this.deEspaldas = false,
  });

  /// De espaldas (si el personaje tiene esas piezas).
  final bool deEspaldas;

  /// Accesorios puestos: { lugar: id } (por ejemplo { "cabeza": "gorro-ovi" }).
  final Map<String, String> accessories;

  /// 'ovejita' u 'ovejito'.
  final String characterId;
  final MascotMood mood;
  final bool talking;

  /// Ancho en pantalla.
  final double size;

  @override
  Widget build(BuildContext context) {
    return SheepPuppet(
      characterId: characterId,
      mood: mood,
      talking: talking,
      width: size,
      accessories: accessories,
      deEspaldas: deEspaldas,
    );
  }
}
