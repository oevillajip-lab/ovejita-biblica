import 'package:material_ui/material_ui.dart';

import '../../../core/resources/recursos.dart';
import '../../../core/ui/game_image.dart';
import '../../../core/ui/icono_juego.dart';

/// Dibujo de la semilla (contenido: assets/iconos/semilla.png, se sube sin
/// compilar). Mientras no esté subido se ve el dibujo de la semilla.
const imagenSemilla = 'assets/iconos/semilla.png';

/// Una cantidad de semillas con su dibujo.
class SemillaCuenta extends StatelessWidget {
  const SemillaCuenta(
    this.cantidad, {
    super.key,
    this.size = 14,
    required this.color,
  });

  final int cantidad;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        '$cantidad',
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w900,
          color: color,
        ),
      ),
      SizedBox(width: size * 0.25),
      SizedBox.square(
        dimension: size * 1.3,
        child: Recursos.instance.existe(imagenSemilla)
            ? const GameImage(imagenSemilla)
            : const IconoJuego(IconoJuego.semilla, size: 40),
      ),
    ],
  );
}
