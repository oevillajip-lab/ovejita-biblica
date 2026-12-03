import 'package:material_ui/material_ui.dart';

/// Hace que [child] entre siempre en el alto disponible: si es más alto, se
/// achica entero (texto incluido) en lugar de salirse de la pantalla o pedir
/// scroll. Si sobra lugar, queda de su tamaño, alineado según [alineacion].
///
/// [child] tiene que medir su propio alto (por ejemplo una Column con
/// `mainAxisSize: MainAxisSize.min`, sin Expanded adentro).
class AjustarAlto extends StatelessWidget {
  const AjustarAlto({
    super.key,
    required this.child,
    this.alineacion = Alignment.topCenter,
  });

  final Widget child;
  final AlignmentGeometry alineacion;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alineacion,
      child: SizedBox(width: box.maxWidth, child: child),
    ),
  );
}
