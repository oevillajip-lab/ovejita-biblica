import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../adventure/adventure_map.dart';
import '../../core/interfaz/interfaz.dart';

/// Cómo se consigue un accesorio (para el que todavía no lo tiene).
String comoConseguir(Accessory a, {required bool tengo}) {
  if (tengo) {
    return Interfaz.t('wardrobe.ficha_accesorio.ya_es_tuyo', '¡Ya es tuyo!');
  }
  final precio = a.precio;
  if (precio != null) {
    return a.nivel > 1
        ? Interfaz.f(
            'wardrobe.ficha_accesorio.se_abre_en_el_nivel_y',
            'Se abre en el nivel {1} y se compra en la tienda por {2} talentos.',
            [a.nivel, precio],
          )
        : Interfaz.f(
            'wardrobe.ficha_accesorio.se_compra_en_la_tienda_por',
            'Se compra en la tienda por {1} talentos.',
            [precio],
          );
  }
  if (a.zone == 0) {
    return Interfaz.t(
      'wardrobe.ficha_accesorio.es_para_todos_ya_deberias_tenerlo',
      'Es para todos: ya deberías tenerlo.',
    );
  }
  final zonas = AdventureMap.cached?.zones ?? const [];
  if (a.zone >= 1 && a.zone <= zonas.length) {
    return Interfaz.f(
      'wardrobe.ficha_accesorio.se_gana_al_completar_en_la',
      'Se gana al completar «{1}» en la Aventura.',
      [zonas[a.zone - 1].name],
    );
  }
  return Interfaz.t(
    'wardrobe.ficha_accesorio.se_gana_en_misiones_y_eventos',
    'Se gana en misiones y eventos especiales.',
  );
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
    confirmLabel:
        accion ?? Interfaz.t('wardrobe.ficha_accesorio.entendido', 'Entendido'),
    cancelLabel: accion == null
        ? null
        : Interfaz.t('wardrobe.ficha_accesorio.cerrar', 'Cerrar'),
  );
}
