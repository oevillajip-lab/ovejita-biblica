import 'package:material_ui/material_ui.dart';

import 'buscador_biblia.dart';

/// El texto de un versículo con las palabras encontradas resaltadas.
class TextoResaltado extends StatelessWidget {
  const TextoResaltado({
    super.key,
    required this.texto,
    required this.palabras,
    required this.estilo,
    required this.resalte,
  });

  final String texto;

  /// Formas sin tildes que se resaltan.
  final Set<String> palabras;
  final TextStyle estilo;
  final Color resalte;

  static final _palabra = RegExp(r'[\p{L}\p{N}]+', unicode: true);

  @override
  Widget build(BuildContext context) {
    final partes = <TextSpan>[];
    var desde = 0;
    for (final m in _palabra.allMatches(texto)) {
      if (m.start > desde) {
        partes.add(TextSpan(text: texto.substring(desde, m.start)));
      }
      final w = m.group(0)!;
      partes.add(
        palabras.contains(BuscadorBiblia.normal(w))
            ? TextSpan(
                text: w,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  backgroundColor: resalte,
                ),
              )
            : TextSpan(text: w),
      );
      desde = m.end;
    }
    if (desde < texto.length) {
      partes.add(TextSpan(text: texto.substring(desde)));
    }
    return Text.rich(TextSpan(children: partes), style: estilo);
  }
}
