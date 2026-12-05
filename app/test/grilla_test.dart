import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/core/interfaz/interfaz.dart';
import 'package:ovejita_biblica/core/ui/app_button.dart';

void main() {
  testWidgets('los botones seguidos van en grilla de 2 por defecto', (t) async {
    final hijos = seccionesServidor(
      'PantallaDePrueba',
      [
        ('arriba', [const Text('titulo')]),
        ('a', [AppButton(label: 'Uno', onPressed: () {})]),
        ('b', [AppButton(label: 'Dos', onPressed: () {})]),
        ('c', [AppButton(label: 'Tres', onPressed: () {})]),
      ],
      botones: const {'a', 'b', 'c'},
    );
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ListView(children: hijos)),
      ),
    );
    expect(find.byType(AppButton), findsNWidgets(3));
    // Uno y Dos en la misma fila; Tres abajo.
    final y1 = t.getTopLeft(find.text('Uno')).dy;
    final y2 = t.getTopLeft(find.text('Dos')).dy;
    final y3 = t.getTopLeft(find.text('Tres')).dy;
    expect((y1 - y2).abs() < 2, isTrue);
    expect(y3 > y1, isTrue);
  });
}
