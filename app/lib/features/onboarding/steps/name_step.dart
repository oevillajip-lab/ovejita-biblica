import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../mascot/mascot_avatar.dart';

/// Paso 3: ponerle nombre al personaje.
class NameStep extends StatefulWidget {
  const NameStep({
    super.key,
    required this.characterId,
    required this.initialName,
    required this.onChanged,
  });

  /// 'ovejita' u 'ovejito'.
  final String characterId;
  final String initialName;
  final ValueChanged<String> onChanged;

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
          '¿Cómo se va a llamar?',
          style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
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
                ? 'Nombre de tu ovejito'
                : 'Nombre de tu ovejita',
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.goldSoft),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.gold, width: 1.5),
            ),
          ),
          onChanged: widget.onChanged,
        ),
      ],
    );
  }
}
