import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/core/servidor/solo_en_linea.dart';

void main() {
  tearDown(() => SoloEnLinea.configurar(const {}));

  test('lo de competencia necesita conexión; la lista viene del servidor', () {
    expect(SoloEnLinea.necesita('liga'), isTrue);
    expect(SoloEnLinea.necesita('rebano'), isTrue);
    expect(SoloEnLinea.necesita('trivia'), isFalse);
    expect(SoloEnLinea.necesita('aventura'), isFalse);
    SoloEnLinea.configurar({
      'solo_en_linea': ['liga', 'retos'],
    });
    expect(SoloEnLinea.necesita('retos'), isTrue);
    expect(SoloEnLinea.necesita('rebano'), isFalse);
    expect(SoloEnLinea.necesita('liga:ranking'), isTrue);
  });

  testWidgets('apagado se ve en gris; prendido queda igual', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            Apagado(apagado: true, child: Text('Liga')),
            Apagado(apagado: false, child: Text('Trivia')),
          ],
        ),
      ),
    );
    expect(
      find.ancestor(
        of: find.text('Liga'),
        matching: find.byType(ColorFiltered),
      ),
      findsOneWidget,
    );
    expect(
      find.ancestor(
        of: find.text('Trivia'),
        matching: find.byType(ColorFiltered),
      ),
      findsNothing,
    );
  });
}
