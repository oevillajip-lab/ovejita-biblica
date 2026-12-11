import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_style.dart';
import 'app_background.dart';

/// Marca roja de algo pendiente: un número (mensajes, pedidos) o, con
/// [GloboAviso.alerta], un «!» (algo por hacer: el reto del día, un examen).
/// Late suave para que se note cada vez que se mira, hasta que se haga.
class GloboAviso extends StatefulWidget {
  const GloboAviso(this.cuenta, {super.key, this.alto = 20});

  /// Cuántos; [alerta] muestra «!»; 0 o menos (salvo alerta), nada.
  final int cuenta;
  final double alto;

  /// Valor de [cuenta] para mostrar «!».
  static const alerta = -1;

  @override
  State<GloboAviso> createState() => _GloboAvisoState();
}

class _GloboAvisoState extends State<GloboAviso>
    with SingleTickerProviderStateMixin {
  late final AnimationController _latido = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _latido.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.cuenta;
    if (c <= 0 && c != GloboAviso.alerta) return const SizedBox.shrink();
    final texto = c == GloboAviso.alerta ? '!' : (c > 99 ? '99+' : '$c');
    return AnimatedBuilder(
      animation: _latido,
      builder: (context, hijo) {
        // Dos latidos cortos y una pausa.
        final t = _latido.value;
        final s = t < 0.5 ? 1 + math.sin(t * 4 * math.pi).abs() * 0.18 : 1.0;
        return Transform.scale(scale: s, child: hijo);
      },
      child: Container(
        constraints: BoxConstraints(minWidth: widget.alto),
        height: widget.alto,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: PlayfulColors.red,
          borderRadius: BorderRadius.circular(widget.alto / 2),
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Text(
          texto,
          maxLines: 1,
          style: TextStyle(
            fontSize: widget.alto * 0.58,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            shadows: Halo.sin,
          ),
        ),
      ),
    );
  }
}
