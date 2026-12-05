import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_image.dart';
import '../liga/liga_screen.dart';
import 'insignia.dart';
import 'liga.dart';
import 'perla.dart';
import '../../core/interfaz/interfaz.dart';

/// Desafíos ya no es un lugar aparte: todo vive en «Mi liga» (desafiar,
/// mis desafíos, mi rango y el ranking), porque los desafíos son los que
/// suben en la liga. Se deja para los avisos y botones viejos.
class DesafiosScreen extends StatelessWidget {
  const DesafiosScreen({super.key, this.abrir});

  /// Desafío a abrir al entrar (desde su notificación).
  final int? abrir;

  @override
  Widget build(BuildContext context) => LigaScreen(abrir: abrir);
}

/// Emblema de mi liga (ya trae el nombre escrito), mis perlas si se
/// saben y el recordatorio de que las perlas solo se ganan en desafíos.
class CabeceraLiga extends StatelessWidget {
  const CabeceraLiga({super.key, required this.grupo, this.perlas});

  final GrupoLiga grupo;

  /// Mis perlas (null: no se muestran).
  final int? perlas;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final mias = perlas;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: e.tarjeta(),
      child: Row(
        children: [
          SizedBox(
            width: 112,
            height: 112,
            child: GameImage(grupo.emblema, semanticLabel: grupo.nombre),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (mias != null) PerlaCuenta(mias, size: 40, color: e.texto),
                const SizedBox(height: 6),
                Text(
                  Interfaz.t(
                    'desafio.desafios_screen.las_perlas_solo_se_ganan_en',
                    'Las perlas solo se ganan en desafíos',
                  ),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: e.texto,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
