import 'package:material_ui/material_ui.dart';

import '../../core/content/juegos_datos.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/diseno.dart';
import '../../core/ui/game_image.dart';
import 'desafio_repository.dart';
import '../../core/interfaz/boton_servidor.dart';

/// Portada de un juego (juegos.json, «portadas»: se cambia sin compilar).
String? portadaDe(JuegoDesafio juego) =>
    JuegosDatos.mapa('portadas')[juego.id] as String?;

/// Portada del juego con su nombre abajo, en una línea. Para elegir a qué
/// juego desafiar y para mostrar datos por juego.
class PortadaJuego extends StatelessWidget {
  const PortadaJuego({super.key, required this.juego, this.onTap, this.debajo});

  final JuegoDesafio juego;
  final VoidCallback? onTap;

  /// Algo más debajo del nombre (por ejemplo, cuántas victorias).
  final Widget? debajo;

  /// Letra del nombre: la misma para todas las portadas de la grilla.
  static TextStyle estiloNombre(bool playful) => TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w800,
    color: playful ? PlayfulColors.outline : AppColors.textPrimary,
  );

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final portada = portadaDe(juego);
    return Semantics(
      button: onTap != null,
      label: juego.nombre,
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: playful ? PlayfulColors.outline : AppColors.goldSoft,
            width: playful ? 2.5 : 1,
          ),
        ),
        child: BotonServidor(
          id: 'desafio.portada_juego.toque_toque',
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
              child: Column(
                children: [
                  Expanded(
                    child: portada == null
                        ? const SizedBox.shrink()
                        : ExcludeSemantics(child: GameImage(portada)),
                  ),
                  const SizedBox(height: 6),
                  TextoUnaLinea(juego.nombre, estilo: estiloNombre(playful)),
                  ?debajo,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Grilla de portadas (3 por fila) con los nombres todos del mismo tamaño.
class GrillaJuegos extends StatelessWidget {
  const GrillaJuegos({
    super.key,
    required this.juegos,
    required this.portada,
    this.alto = 1.0,
  });

  final List<JuegoDesafio> juegos;
  final Widget Function(JuegoDesafio juego) portada;

  /// Proporción ancho/alto de cada portada.
  final double alto;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    const columnas = 3;
    const separacion = 10.0;
    return LayoutBuilder(
      builder: (context, box) {
        final ancho =
            (box.maxWidth - separacion * (columnas - 1)) / columnas - 12;
        return TamanoComun(
          tamano: Diseno.tamanoParaTodos(
            textos: [for (final j in juegos) j.nombre],
            estilo: PortadaJuego.estiloNombre(playful),
            ancho: ancho,
            escala: MediaQuery.textScalerOf(context),
          ),
          child: GridView.count(
            crossAxisCount: columnas,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: separacion,
            crossAxisSpacing: separacion,
            childAspectRatio: alto,
            children: [for (final j in juegos) portada(j)],
          ),
        );
      },
    );
  }
}
