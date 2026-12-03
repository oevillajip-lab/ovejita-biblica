import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_style.dart';
import '../diseno.dart';
import '../game_image.dart';

/// Un botón de una [FilaBotones].
@immutable
class BotonFila {
  const BotonFila({
    required this.titulo,
    this.icono,
    this.imagen,
    required this.color,
    required this.alTocar,
    this.globo = 0,
  }) : assert(icono != null || imagen != null);

  final String titulo;

  /// Ícono del botón (en niños va blanco sobre [color]; en mayores, dorado).
  final IconData? icono;

  /// Dibujo del juego en lugar del ícono (por ejemplo la estrella).
  final String? imagen;

  /// Color del botón en niños.
  final Color color;
  final VoidCallback alTocar;

  /// Numerito rojo (pendientes, cantidad).
  final int globo;
}

/// Botones del mismo tamaño en una fila (docs/diseno.md): ícono arriba y
/// título abajo, todos los títulos con la misma letra. Llenan el ancho, así
/// no quedan huecos a los costados.
class FilaBotones extends StatelessWidget {
  const FilaBotones({super.key, required this.botones, this.alto = 76});

  final List<BotonFila> botones;
  final double alto;

  static const _separacion = 8.0;

  @override
  Widget build(BuildContext context) {
    final ninos = AppStyleData.of(context).isPlayful;
    return LayoutBuilder(
      builder: (context, box) {
        final ancho =
            (box.maxWidth - _separacion * (botones.length - 1)) /
                botones.length -
            12;
        return TamanoComun(
          tamano: Diseno.tamanoParaTodos(
            textos: [for (final b in botones) b.titulo],
            estilo: _estilo(ninos),
            ancho: ancho,
            escala: MediaQuery.textScalerOf(context),
          ),
          child: SizedBox(
            height: alto,
            child: Row(
              children: [
                for (final (i, b) in botones.indexed) ...[
                  if (i > 0) const SizedBox(width: _separacion),
                  Expanded(child: _Boton(b, ninos: ninos)),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  static TextStyle _estilo(bool ninos) => TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w800,
    color: ninos ? Colors.white : AppColors.textPrimary,
    shadows: ninos
        ? const [Shadow(color: PlayfulColors.outline, offset: Offset(0, 1))]
        : null,
  );
}

class _Boton extends StatelessWidget {
  const _Boton(this.b, {required this.ninos});

  final BotonFila b;
  final bool ninos;

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(ninos ? 18 : 16);
    return Semantics(
      button: true,
      label: b.titulo,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Material(
              color: ninos ? b.color : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: radio,
                side: BorderSide(
                  color: ninos ? PlayfulColors.outline : AppColors.goldSoft,
                  width: ninos ? 3 : 1.2,
                ),
              ),
              child: InkWell(
                borderRadius: radio,
                onTap: b.alTocar,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: b.imagen != null
                            ? GameImage(b.imagen!)
                            : FittedBox(
                                child: Icon(
                                  b.icono,
                                  color: ninos ? Colors.white : AppColors.gold,
                                ),
                              ),
                      ),
                      const SizedBox(height: 4),
                      TextoUnaLinea(
                        b.titulo,
                        estilo: FilaBotones._estilo(ninos),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (b.globo > 0)
            Positioned(
              right: -4,
              top: -6,
              child: Container(
                constraints: const BoxConstraints(minWidth: 20),
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: PlayfulColors.red,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Text(
                  b.globo > 99 ? '99+' : '${b.globo}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
