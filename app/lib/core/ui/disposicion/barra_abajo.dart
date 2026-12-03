import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_style.dart';
import '../diseno.dart';

/// Un botón de la barra de abajo.
@immutable
class BotonBarra {
  const BotonBarra({
    required this.titulo,
    required this.icono,
    required this.color,
    required this.alTocar,
    this.globo = 0,
    this.destacado = false,
  });

  final String titulo;

  /// El dibujo (ícono o imagen del contenido), ya del tamaño que va.
  final Widget icono;

  /// Color del botón destacado en niños.
  final Color color;
  final VoidCallback alTocar;

  /// Numerito rojo (pendientes).
  final int globo;

  /// El del medio («¡Jugar!»): más grande y levantado.
  final bool destacado;
}

/// Barra fija de abajo, como en los juegos: siempre a mano, del mismo alto
/// en todos los teléfonos. Los títulos van todos del mismo tamaño.
class BarraAbajo extends StatelessWidget {
  const BarraAbajo({super.key, required this.botones});

  final List<BotonBarra> botones;

  @override
  Widget build(BuildContext context) {
    final ninos = AppStyleData.of(context).isPlayful;
    final abajo = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(6, 6, 6, 8 + abajo),
      decoration: BoxDecoration(
        color: ninos ? PlayfulColors.outline : Colors.white,
        border: ninos
            ? null
            : const Border(top: BorderSide(color: AppColors.apagado)),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final ancho = box.maxWidth / botones.length - 8;
          return TamanoComun(
            tamano: Diseno.tamanoParaTodos(
              textos: [for (final b in botones) b.titulo],
              estilo: _estilo(ninos, false),
              ancho: ancho,
              escala: MediaQuery.textScalerOf(context),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final b in botones)
                  Expanded(child: _Boton(b, ninos: ninos)),
              ],
            ),
          );
        },
      ),
    );
  }

  static TextStyle _estilo(bool ninos, bool destacado) => TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w800,
    color: ninos
        ? Colors.white
        : (destacado ? AppColors.textPrimary : AppColors.textSecondary),
  );
}

class _Boton extends StatelessWidget {
  const _Boton(this.b, {required this.ninos});

  final BotonBarra b;
  final bool ninos;

  @override
  Widget build(BuildContext context) {
    final contenido = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            b.icono,
            if (b.globo > 0)
              Positioned(
                right: -10,
                top: -6,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18),
                  height: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: PlayfulColors.red,
                    borderRadius: BorderRadius.circular(9),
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
        const SizedBox(height: 2),
        TextoUnaLinea(b.titulo, estilo: BarraAbajo._estilo(ninos, b.destacado)),
      ],
    );
    final Widget cara = b.destacado
        ? Transform.translate(
            offset: const Offset(0, -12),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: ninos ? b.color : null,
                gradient: ninos ? null : AppColors.oroPulido,
                borderRadius: BorderRadius.circular(20),
                border: ninos
                    ? Border.all(color: PlayfulColors.outline, width: 3)
                    : null,
                boxShadow: [
                  BoxShadow(
                    color: ninos
                        ? PlayfulColors.outline
                        : AppColors.gold.withValues(alpha: 0.35),
                    offset: const Offset(0, 4),
                    blurRadius: ninos ? 0 : 12,
                  ),
                ],
              ),
              child: contenido,
            ),
          )
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: contenido,
          );
    return Semantics(
      button: true,
      label: b.titulo,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: b.alTocar,
        child: cara,
      ),
    );
  }
}
