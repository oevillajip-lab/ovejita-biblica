import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_style.dart';
import '../../core/ui/app_button.dart';
import '../../core/interfaz/interfaz.dart';

/// Botón «Revancha · 23:59»: cuánto falta para que se termine la revancha
/// (las 24 horas del desafío original). Se actualiza solo.
class BotonRevancha extends StatefulWidget {
  const BotonRevancha({
    super.key,
    required this.hasta,
    required this.onTap,
    this.ancho = 120,
  });

  final DateTime? hasta;
  final VoidCallback onTap;
  final double ancho;

  /// «Revancha · 23:59» (horas y minutos que faltan).
  static String texto(DateTime? hasta, DateTime ahora) {
    if (hasta == null) {
      return Interfaz.t('desafio.boton_revancha.revancha', 'Revancha');
    }
    final m = hasta.difference(ahora).inMinutes.clamp(0, 24 * 60);
    final mm = (m % 60).toString().padLeft(2, '0');
    return Interfaz.f(
      'desafio.boton_revancha.revancha_2',
      'Revancha · {1}:{2}',
      [m ~/ 60, mm],
    );
  }

  @override
  State<BotonRevancha> createState() => _BotonRevanchaState();
}

class _BotonRevanchaState extends State<BotonRevancha> {
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    _reloj = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.ancho,
    child: AppButton(
      id: 'desafio.boton_revancha.boton',
      label: BotonRevancha.texto(widget.hasta, DateTime.now()),
      color: PlayfulColors.red,
      compact: true,
      onPressed: widget.onTap,
    ),
  );
}
