import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/ui/app_background.dart';
import '../../../core/ui/player_avatar.dart';
import '../../mascot/mascot_avatar.dart';
import '../../../core/interfaz/interfaz.dart';

/// Paso 3: ponerle nombre al personaje.
class NameStep extends StatefulWidget {
  const NameStep({
    super.key,
    required this.characterId,
    required this.initialName,
    required this.onChanged,
    required this.avatarColor,
    required this.onAvatarColor,
  });

  /// 'ovejita' u 'ovejito'.
  final String characterId;
  final String initialName;
  final ValueChanged<String> onChanged;

  /// Color del ícono del jugador (la cabecita de su ovejita).
  final String avatarColor;
  final ValueChanged<String> onAvatarColor;

  @override
  State<NameStep> createState() => _NameStepState();
}

class _NameStepState extends State<NameStep> {
  late final _controller = TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          Interfaz.t(
            'steps.name_step.como_se_va_a_llamar',
            '¿Cómo se va a llamar?',
          ),
          style: text.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: TextoFondo.fuerte(context),
          ),
        ),
        const SizedBox(height: 24),
        Center(child: MascotAvatar(characterId: widget.characterId, size: 160)),
        const SizedBox(height: 24),
        TextField(
          controller: _controller,
          maxLength: 30,
          textCapitalization: TextCapitalization.words,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: widget.characterId == 'ovejito'
                ? Interfaz.t(
                    'steps.name_step.nombre_de_tu_carnerito',
                    'Nombre de tu carnerito',
                  )
                : Interfaz.t(
                    'steps.name_step.nombre_de_tu_ovejita',
                    'Nombre de tu ovejita',
                  ),
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: AppColors.goldSoft),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: AppColors.gold, width: 1.5),
            ),
          ),
          onChanged: widget.onChanged,
        ),
        const SizedBox(height: 8),
        Text(
          Interfaz.t(
            'steps.name_step.elige_el_color_de_tu_icono',
            'Elige el color de tu ícono',
          ),
          textAlign: TextAlign.center,
          style: text.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: TextoFondo.fuerte(context),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: PlayerAvatar(
            characterId: widget.characterId,
            colorId: widget.avatarColor,
            size: 84,
          ),
        ),
        const SizedBox(height: 12),
        AvatarColorPicker(
          selected: widget.avatarColor,
          onChanged: widget.onAvatarColor,
        ),
      ],
    );
  }
}
