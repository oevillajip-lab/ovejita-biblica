import 'package:material_ui/material_ui.dart';

/// Molde de las pantallas del juego (docs/diseno.md): todo entra en una
/// pantalla, sin scroll del marco. Arriba lo fijo (puntos, ajustes), al
/// medio el contenido que ocupa todo lo que sobra y abajo la barra.
///
/// El contenido del medio recibe el alto exacto que queda; para que nunca
/// se salga se arma con Expanded/Flexible o con [AjustarAlto]. Las listas
/// que de verdad son largas se mueven solo dentro de su propio recuadro.
class PantallaFija extends StatelessWidget {
  const PantallaFija({
    super.key,
    this.arriba = const [],
    required this.cuerpo,
    this.abajo,
    this.margen = const EdgeInsets.symmetric(horizontal: 16),
  });

  /// Lo fijo de arriba, en orden (cabecera, avisos chiquitos...).
  final List<Widget> arriba;

  /// El contenido: ocupa todo el alto que sobra.
  final Widget cuerpo;

  /// La barra de abajo (sin margen a los costados).
  final Widget? abajo;

  final EdgeInsetsGeometry margen;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: abajo == null,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (arriba.isNotEmpty)
          Padding(
            padding: margen.add(const EdgeInsets.only(top: 10)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: arriba,
            ),
          ),
        Expanded(
          child: Padding(padding: margen, child: cuerpo),
        ),
        ?abajo,
      ],
    ),
  );
}
