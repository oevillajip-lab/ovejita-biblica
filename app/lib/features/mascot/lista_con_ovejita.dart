import 'package:material_ui/material_ui.dart';

import 'ovejita_paseando.dart';

/// Lista que nunca deja un hueco abajo (docs/diseno.md): si lo de adentro
/// es más corto que la pantalla, el lugar que sobra lo ocupa la ovejita
/// paseando; si es más largo, se mueve como cualquier lista.
class ListaConOvejita extends StatelessWidget {
  const ListaConOvejita({
    super.key,
    required this.children,
    this.padding = EdgeInsets.zero,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = padding.resolve(Directionality.of(context));
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: p.copyWith(bottom: 0),
          sliver: SliverList.list(children: children),
        ),
        // El alto que sobra se calcula con lo que ocupa lo de arriba (no
        // con lo que se ve), así no cambia al moverse.
        SliverLayoutBuilder(
          builder: (context, c) {
            final sobra = c.viewportMainAxisExtent - c.precedingScrollExtent;
            return SliverToBoxAdapter(
              child: SizedBox(
                height: sobra > p.bottom ? sobra : p.bottom,
                child: sobra > p.bottom
                    ? Padding(
                        padding: EdgeInsets.fromLTRB(p.left, 0, p.right, 0),
                        child: const OvejitaPaseando(),
                      )
                    : null,
              ),
            );
          },
        ),
      ],
    );
  }
}
