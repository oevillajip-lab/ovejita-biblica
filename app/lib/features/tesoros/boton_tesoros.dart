import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/ui/game_image.dart';
import 'tesoros_datos.dart';
import 'tesoros_ventana.dart';

/// El botoncito Tesoros, el mismo del inicio pero más chico: aparece al lado
/// de la ovejita en el perfil y abre lo que ganó ese jugador (medallas y
/// tesoros).
class BotonTesoros extends StatelessWidget {
  const BotonTesoros({
    super.key,
    required this.tesoros,
    required this.lado,
    this.nombreDueno,
  });

  final TesorosDe tesoros;

  /// Ancho y alto del botón.
  final double lado;

  /// Nombre del jugador si no es la ovejita propia.
  final String? nombreDueno;

  /// El dibujo del botón (el mismo medallón del inicio).
  static const dibujo = 'assets/inicio/tesoros.png';

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: Interfaz.f('tesoros.boton_tesoros.tesoros', 'Tesoros: {1}', [
      tesoros.medallas.length + tesoros.tesoros.length,
    ]),
    child: BotonServidor(
      id: 'tesoros.boton_tesoros.ver',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => unawaited(
          abrirTesoros(context, tesoros: tesoros, dueno: nombreDueno),
        ),
        child: SizedBox(
          width: lado,
          height: lado,
          child: const GameImage(dibujo, filterQuality: FilterQuality.high),
        ),
      ),
    ),
  );
}
