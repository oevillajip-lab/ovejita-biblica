import 'package:material_ui/material_ui.dart';

/// Hace que [child] entre entero en el lugar que tiene: si es más alto, se
/// achica parejo (texto incluido) en vez de cortarse u obligar a bajar. Si
/// entra, queda tal cual. Las pantallas de juego no se desplazan nunca.
class Encoger extends StatelessWidget {
  const Encoger({
    super.key,
    required this.child,
    this.alignment = Alignment.center,
  });

  final Widget child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      // Con el ancho de verdad, así el texto se acomoda en renglones antes
      // de achicarse.
      child: SizedBox(width: box.maxWidth, child: child),
    ),
  );
}
