import 'package:material_ui/material_ui.dart';

/// Reglas de diseño del juego, escritas en el código para que no dependan
/// de que alguien se acuerde (ver docs/guia-diseno.md):
///
/// 1. Los textos van en una sola línea y nunca se encimen: si no entran, se
///    achican; nunca se cortan en dos ni se agrandan ([TextoUnaLinea]).
/// 2. Textos hermanos (las frases de una fila de botones) tienen todos el
///    mismo tamaño: el que le sirve al más largo ([TamanoComun]).
/// 3. Letra clara sobre fondo oscuro y letra oscura sobre fondo claro
///    ([Diseno.textoSobre]).
/// 4. Íconos: solo los dibujos del juego (GameImage / iconos del contenido),
///    nunca emojis ni íconos genéricos en lugares nuevos.
abstract final class Diseno {
  /// Color de letra que se lee bien sobre [fondo].
  static Color textoSobre(
    Color fondo, {
    Color claro = Colors.white,
    Color oscuro = const Color(0xFF2B2B2B),
  }) => fondo.computeLuminance() < 0.45 ? claro : oscuro;

  /// Tamaño de letra para que TODOS los [textos] entren en una línea de
  /// [ancho], sin pasar de [estilo].fontSize. Se usa el mismo para todos.
  static double tamanoParaTodos({
    required List<String> textos,
    required TextStyle estilo,
    required double ancho,
    TextScaler escala = TextScaler.noScaling,
  }) {
    final base = estilo.fontSize ?? 14;
    var tamano = base;
    for (final t in textos) {
      final medida = TextPainter(
        text: TextSpan(
          text: t,
          style: estilo.copyWith(fontSize: base),
        ),
        maxLines: 1,
        textDirection: TextDirection.ltr,
        textScaler: escala,
      )..layout();
      if (medida.width > ancho && medida.width > 0) {
        final posible = base * ancho / medida.width;
        if (posible < tamano) tamano = posible;
      }
    }
    return tamano;
  }
}

/// Texto de una sola línea: si no entra se achica, nunca se corta ni pasa a
/// dos renglones. Con [TamanoComun] arriba usa ese tamaño fijo.
class TextoUnaLinea extends StatelessWidget {
  const TextoUnaLinea(this.texto, {super.key, required this.estilo});

  final String texto;
  final TextStyle estilo;

  @override
  Widget build(BuildContext context) {
    final comun = TamanoComun.de(context);
    final texto = Text(
      this.texto,
      maxLines: 1,
      softWrap: false,
      style: comun == null ? estilo : estilo.copyWith(fontSize: comun),
    );
    return FittedBox(fit: BoxFit.scaleDown, child: texto);
  }
}

/// Da el mismo tamaño de letra a todos los [TextoUnaLinea] de adentro.
class TamanoComun extends InheritedWidget {
  const TamanoComun({super.key, required this.tamano, required super.child});

  final double tamano;

  static double? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TamanoComun>()?.tamano;

  @override
  bool updateShouldNotify(TamanoComun oldWidget) => tamano != oldWidget.tamano;
}
