import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/ui/texto_que_se_desliza.dart';

/// Un texto largo no se corta: queda en su cuadro y baja solo; uno corto se
/// ve entero, sin cuadro ni barra.
void main() {
  Widget con(String texto, {double alto = 80}) => MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 200,
        child: TextoQueSeDesliza(
          texto,
          estilo: const TextStyle(fontSize: 16),
          alturaMaxima: alto,
        ),
      ),
    ),
  );

  testWidgets('un texto corto se ve entero, sin cuadro', (tester) async {
    await tester.pumpWidget(con('¿Quién construyó el arca?'));
    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(find.text('¿Quién construyó el arca?'), findsOneWidget);
  });

  testWidgets('un texto largo queda en su cuadro y baja hasta el final', (
    tester,
  ) async {
    final largo = List.filled(40, 'palabra').join(' ');
    await tester.pumpWidget(con(largo));
    final cuadro = tester.getSize(find.byType(SingleChildScrollView));
    expect(cuadro.height, 80, reason: 'no pasa de la altura máxima');
    final control = tester
        .widget<SingleChildScrollView>(find.byType(SingleChildScrollView))
        .controller!;
    expect(control.offset, 0, reason: 'primero se lee el principio');
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 60));
    await tester.pumpAndSettle();
    expect(
      control.offset,
      control.position.maxScrollExtent,
      reason: 'después baja solo hasta mostrar todo',
    );
    expect(control.offset, greaterThan(0));
  });
}
