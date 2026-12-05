import 'package:material_ui/material_ui.dart';

import '../../features/mascot/mascot_avatar.dart';
import '../mascot/mascot_mood.dart';
import '../theme/app_style.dart';
import '../interfaz/interfaz.dart';

/// Colores de fondo para el ícono del jugador. Cada jugador elige uno en su
/// perfil; junto con su ovejita (y luego sus accesorios) hace que cada ícono
/// sea distinto.
const avatarColors = <String, Color>{
  'celeste': Color(0xFF7FCBEF),
  'amarillo': Color(0xFFFFD866),
  'naranja': Color(0xFFFFB067),
  'rosa': Color(0xFFF7A1C4),
  'violeta': Color(0xFFC3A6F5),
  'verde': Color(0xFF9EDB7E),
  'turquesa': Color(0xFF6FD6C8),
  'coral': Color(0xFFF58E84),
};

Color avatarColor(String? id) => avatarColors[id] ?? avatarColors.values.first;

/// Ícono del jugador: la cabecita de su propia ovejita sobre su color.
class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({
    super.key,
    required this.characterId,
    this.colorId,
    this.size = 48,
    this.mood = MascotMood.happy,
  });

  final String characterId;
  final String? colorId;
  final double size;
  final MascotMood mood;

  @override
  Widget build(BuildContext context) {
    final puppetWidth = size * 1.25;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: avatarColor(colorId),
        border: Border.all(
          color: PlayfulColors.outline,
          width: size > 60 ? 3.5 : 2.5,
        ),
      ),
      child: ClipOval(
        child: OverflowBox(
          alignment: Alignment.topCenter,
          maxWidth: puppetWidth,
          maxHeight: puppetWidth * 1.4,
          child: Transform.translate(
            offset: Offset(0, size * 0.02),
            child: IgnorePointer(
              child: MascotAvatar(
                characterId: characterId,
                mood: mood,
                size: puppetWidth,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Selector del color del ícono.
class AvatarColorPicker extends StatelessWidget {
  const AvatarColorPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final e in avatarColors.entries)
          Semantics(
            label: Interfaz.f('ui.player_avatar.color', 'Color {1}', [e.key]),
            selected: e.key == selected,
            button: true,
            child: GestureDetector(
              onTap: () => onChanged(e.key),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: e.value,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: PlayfulColors.outline,
                    width: e.key == selected ? 4 : 1.5,
                  ),
                ),
                child: e.key == selected
                    ? const Icon(
                        Icons.check_rounded,
                        color: PlayfulColors.outline,
                      )
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}
