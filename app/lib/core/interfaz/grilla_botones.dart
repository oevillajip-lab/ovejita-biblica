import 'package:material_ui/material_ui.dart';

import '../ui/app_button.dart';
import '../ui/diseno.dart';

/// Botones en [columnas] (1, 2 o 3) del mismo ancho y con el mismo tamaño
/// de letra (el que le sirve al texto más largo): nada se corta ni se
/// encima, y no hace falta bajar tanto. Las columnas las elige el servidor.
class GrillaBotones extends StatelessWidget {
  const GrillaBotones({
    super.key,
    required this.columnas,
    required this.botones,
  });

  final int columnas;
  final List<Widget> botones;

  static const _separacion = 10.0;

  @override
  Widget build(BuildContext context) {
    final n = columnas.clamp(1, 3);
    if (n == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, b) in botones.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            b,
          ],
        ],
      );
    }
    final listos = [for (final b in botones) b is AppButton ? b.compacto() : b];
    return LayoutBuilder(
      builder: (context, box) {
        final ancho = (box.maxWidth - _separacion * (n - 1)) / n;
        final textos = [
          for (final b in listos)
            if (b is AppButton) b.textoVisible,
        ];
        final tamano = Diseno.tamanoParaTodos(
          textos: textos,
          estilo: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          // Lo que queda adentro del botón (bordes y márgenes).
          ancho: ancho - 40,
          escala: MediaQuery.textScalerOf(context),
        );
        return TamanoComun(
          tamano: tamano,
          child: Column(
            children: [
              for (var f = 0; f < listos.length; f += n) ...[
                if (f > 0) const SizedBox(height: _separacion),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var c = 0; c < n; c++) ...[
                      if (c > 0) const SizedBox(width: _separacion),
                      Expanded(
                        child: f + c < listos.length
                            ? listos[f + c]
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
