import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/core/ui/boton_leer.dart';

/// El parlante late al aparecer, pero el anillo se dibuja afuera: si midiera,
/// el alto de la fila cambiaría en cada cuadro y lo de alrededor (la pregunta
/// de trivia, por ejemplo) se movería solo.
void main() {
  testWidgets('el latido no cambia el tamaño del parlante', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(child: BotonLeer(texto: 'Hola', tamano: 26)),
      ),
    );
    final primero = tester.getSize(find.byType(BotonLeer));

    // Varios cuadros a lo largo del latido: el tamaño no se mueve.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
      expect(
        tester.getSize(find.byType(BotonLeer)),
        primero,
        reason: 'el anillo del latido no debe medir',
      );
    }
    expect(tester.takeException(), isNull);
  });
}
