import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../navegacion/ir_a.dart';
import '../ui/game_dialog.dart';
import 'interfaz.dart';

/// Cualquier botón con un [id]: desde el servidor se puede ocultar, apagar
/// (muestra un mensaje al tocarlo) o hacer que lleve a otro lugar.
class BotonServidor extends StatelessWidget {
  const BotonServidor({super.key, required this.id, required this.child});

  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final b = Interfaz.boton(id);
    if (b == null) return child;
    if (b.oculto) return const SizedBox.shrink();
    if (!b.apagado && b.accion == null) return child;
    // Se tapa el botón: el toque lo maneja el servidor.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => unawaited(tocarServidor(context, b)),
      child: AbsorbPointer(child: child),
    );
  }
}

/// Lo que hace un botón apagado o desviado desde el servidor.
Future<void> tocarServidor(BuildContext context, BotonServidorDatos b) async {
  if (b.apagado) {
    await showGameDialog(
      context,
      title: Interfaz.t('interfaz.vuelve_pronto', 'Vuelve pronto'),
      message:
          b.mensaje ??
          Interfaz.t(
            'interfaz.no_disponible',
            'Esto no está disponible por ahora.',
          ),
    );
    return;
  }
  final accion = b.accion;
  if (accion != null) await IrA.ir(accion);
}
