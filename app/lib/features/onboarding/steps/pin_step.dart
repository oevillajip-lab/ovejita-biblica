import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/ui/app_background.dart';
import '../../../core/ui/pin_field.dart';
import '../../../core/interfaz/interfaz.dart';

/// Paso para el adulto (solo perfiles de niños): crear un PIN de 4 números
/// que protege el cambio de rango de edad y otros ajustes.
class PinStep extends StatefulWidget {
  const PinStep({super.key, required this.onChanged});

  /// Devuelve el PIN cuando los dos campos coinciden y tienen 4 números; si no, null.
  final ValueChanged<String?> onChanged;

  @override
  State<PinStep> createState() => _PinStepState();
}

class _PinStepState extends State<PinStep> {
  final _pin = TextEditingController();
  final _repeat = TextEditingController();

  @override
  void dispose() {
    _pin.dispose();
    _repeat.dispose();
    super.dispose();
  }

  void _update() {
    final ok = _pin.text.length == 4 && _pin.text == _repeat.text;
    widget.onChanged(ok ? _pin.text : null);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final mismatch = _repeat.text.length == 4 && _pin.text != _repeat.text;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          Interfaz.t('steps.pin_step.para_el_adulto', 'Para el adulto'),
          style: text.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: TextoFondo.fuerte(context),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          Interfaz.t(
            'steps.pin_step.crea_un_pin_de_4_numeros',
            'Crea un PIN de 4 números. Se va a pedir para cambiar la edad del jugador y otros ajustes, así los más chicos no los cambian solos.',
          ),
          style: text.bodyMedium?.copyWith(color: TextoFondo.suave(context)),
        ),
        const SizedBox(height: 24),
        PinField(
          controller: _pin,
          label: Interfaz.t('steps.pin_step.pin', 'PIN'),
          onChanged: (_) => _update(),
        ),
        const SizedBox(height: 16),
        PinField(
          controller: _repeat,
          label: Interfaz.t('steps.pin_step.repetir_pin', 'Repetir PIN'),
          onChanged: (_) => _update(),
        ),
        if (mismatch) ...[
          const SizedBox(height: 12),
          Text(
            Interfaz.t(
              'steps.pin_step.los_pin_no_coinciden',
              'Los PIN no coinciden.',
            ),
            style: TextStyle(color: AppColors.error),
          ),
        ],
      ],
    );
  }
}
