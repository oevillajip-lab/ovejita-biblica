import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../adventure/adventure_map.dart';

/// Cómo se consigue un accesorio (para el que todavía no lo tiene).
String comoConseguir(Accessory a, {required bool tengo}) {
  if (tengo) return '¡Ya es tuyo!';
  final precio = a.precio;
  if (precio != null) {
    return a.nivel > 1
        ? 'Se abre en el nivel ${a.nivel} y se compra en la tienda por '
              '$precio talentos.'
        : 'Se compra en la tienda por $precio talentos.';
  }
  if (a.zone == 0) return 'Es para todos: ya deberías tenerlo.';
  final zonas = AdventureMap.cached?.zones ?? const [];
  if (a.zone >= 1 && a.zone <= zonas.length) {
    return 'Se gana al completar «${zonas[a.zone - 1].name}» en la Aventura.';
  }
  return 'Se gana en misiones y eventos especiales.';
}

/// Ficha de un accesorio: su dibujo suelto, su nombre, su explicación y cómo
/// se consigue. [accion] agrega un botón (por ejemplo «Sacar del estante»).
/// Devuelve true si se tocó ese botón.
Future<bool> mostrarFichaAccesorio(
  BuildContext context,
  Accessory a, {
  required bool tengo,
  String? accion,
}) {
  final texto = a.texto;
  final como = comoConseguir(a, tengo: tengo);
  return showGameDialog(
    context,
    title: a.name,
    message: [
      if (texto.isNotEmpty) texto,
      if (!tengo || accion == null) como,
    ].join('\n\n'),
    picture: SizedBox(
      height: 120,
      child: Opacity(opacity: tengo ? 1 : 0.55, child: GameImage(a.icono)),
    ),
    confirmLabel: accion ?? 'Entendido',
    cancelLabel: accion == null ? null : 'Cerrar',
  );
}
