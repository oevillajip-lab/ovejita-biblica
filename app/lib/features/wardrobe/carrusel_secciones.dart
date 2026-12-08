import 'package:material_ui/material_ui.dart';

import '../../core/interfaz/boton_servidor.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/diseno.dart';

/// Botones de sección (Túnicas, Gorros, Gafas…) todos del mismo tamaño, en
/// una fila que se desliza de costado. Lo usan el Armario y la Tienda.
class CarruselSecciones extends StatelessWidget {
  const CarruselSecciones({
    super.key,
    required this.nombres,
    required this.elegido,
    required this.onElegir,
  });

  final List<String> nombres;
  final String elegido;
  final ValueChanged<String> onElegir;

  /// Alto fijo: el panel del Armario pide su alto antes de dibujarse y una
  /// fila que se desliza no sabe contestarlo sola.
  static const alto = 46.0;
  static const ancho = 112.0;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return SizedBox(
      height: alto,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: nombres.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, k) {
          final nombre = nombres[k];
          final si = nombre == elegido;
          return BotonServidor(
            id: 'wardrobe.carrusel.seccion',
            child: GestureDetector(
              onTap: () => onElegir(nombre),
              child: Container(
                width: ancho,
                margin: const EdgeInsets.symmetric(vertical: 3),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  // Fondo claro con letra oscura; el elegido, fondo de color
                  // con letra blanca.
                  color: si
                      ? (playful ? PlayfulColors.blue : AppColors.gold)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: playful ? PlayfulColors.outline : AppColors.goldSoft,
                    width: playful ? 2 : 1,
                  ),
                ),
                child: TextoUnaLinea(
                  nombre,
                  estilo: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: si ? Colors.white : AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
