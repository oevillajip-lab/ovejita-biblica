import 'package:material_ui/material_ui.dart';

import '../interfaz/interfaz.dart';
import '../theme/app_colors.dart';
import '../ui/diseno.dart';

/// El cartelito «¡Nuevo!» de todo el juego (logros, armario, álbum…).
class MarcaNuevo extends StatelessWidget {
  const MarcaNuevo({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: PlayfulColors.orange,
      borderRadius: BorderRadius.circular(8),
    ),
    child: TextoUnaLinea(
      Interfaz.t('novedades.marca_nuevo.nuevo', '¡Nuevo!'),
      estilo: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: Colors.white,
      ),
    ),
  );
}
