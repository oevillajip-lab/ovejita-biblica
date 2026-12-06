import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/core/resources/recursos.dart';

/// Un dibujo que el servidor nombró mal (o renombró, como pasó con el mapa
/// del diluvio) tiene que dejar un hueco, no la caja de error de Flutter:
/// el contenido se arregla sin compilar, pero mientras tanto no se rompe.
void main() {
  testWidgets('una imagen que falta deja un hueco y no rompe la pantalla', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 100,
          height: 100,
          child: Image(
            image: Recursos.instance.imagen('assets/no-existe-a-proposito.png'),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(find.byType(Image), findsOneWidget);
  });
}
