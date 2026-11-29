import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Campo para escribir un PIN de 4 números.
class PinField extends StatelessWidget {
  const PinField({
    super.key,
    required this.controller,
    this.label,
    this.autofocus = false,
    this.onChanged,
  });

  final TextEditingController controller;
  final String? label;
  final bool autofocus;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      obscureText: true,
      obscuringCharacter: '●',
      maxLength: 4,
      textAlign: TextAlign.center,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: const TextStyle(
        fontSize: 30,
        letterSpacing: 18,
        fontWeight: FontWeight.w700,
      ),
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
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
    );
  }
}

/// Pide el PIN de adulto en un diálogo. Devuelve el PIN escrito o null.
Future<String?> askParentalPin(BuildContext context, {String? message}) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('PIN de adulto'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (message != null) ...[Text(message), const SizedBox(height: 16)],
          PinField(controller: controller, autofocus: true),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: const Text('Aceptar'),
        ),
      ],
    ),
  );
}
