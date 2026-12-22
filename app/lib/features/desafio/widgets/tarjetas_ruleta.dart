import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/ui/diseno.dart';
import '../../../core/ui/icono_juego.dart';
import '../../roulette/roulette_category.dart';

/// Las tarjetas de un jugador: una por categoría, encendida si ya la ganó.
class TarjetasRuleta extends StatelessWidget {
  const TarjetasRuleta({
    super.key,
    required this.nombre,
    required this.ganadas,
  });

  final String nombre;
  final Set<String> ganadas;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: TextoUnaLinea(
          nombre,
          estilo: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      for (final c in RouletteCategory.all)
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: CircleAvatar(
            radius: 15,
            backgroundColor: ganadas.contains(c.id)
                ? c.color
                : const Color(0xFFE6E1D6),
            child: ganadas.contains(c.id)
                ? const IconoJuego(IconoJuego.copa, size: 20)
                : c.icono(20, apagado: true),
          ),
        ),
    ],
  );
}
