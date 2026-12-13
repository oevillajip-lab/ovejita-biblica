import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/core/interfaz/boton_servidor.dart';
import 'package:ovejita_biblica/core/interfaz/interfaz.dart';
import 'package:ovejita_biblica/core/destinos/destinos.dart';

Widget _app(Widget hijo) => MaterialApp(
  home: Scaffold(body: Center(child: hijo)),
);

void main() {
  tearDown(() => Interfaz.instance.usar(const {}));

  test('textos con huecos: el servidor puede mover los valores', () {
    expect(
      Interfaz.f('x.puntos', 'Tienes {1} de {2}', [3, 5]),
      'Tienes 3 de 5',
    );
    Interfaz.instance.usar({
      'textos': {'x.puntos': '{2} en total, llevas {1}'},
    });
    expect(
      Interfaz.f('x.puntos', 'Tienes {1} de {2}', [3, 5]),
      '5 en total, llevas 3',
    );
  });

  test('lo visual de una pieza se lee y lo raro se acomoda', () {
    final d = BotonServidorDatos.fromJson({
      'escala': 9,
      'mover': [10, -500],
      'latido': 0.1,
      'girando': 4,
      'imagen': 'assets/otro.png',
    });
    expect(d.escala, 4);
    expect(d.moverX, 10);
    expect(d.moverY, -400);
    expect(d.latido, 0.1);
    expect(d.girando, 4);
    expect(d.imagen, 'assets/otro.png');
    expect(d.cambiaVista, isTrue);
    expect(d.tocaServidor, isFalse);
    expect(BotonServidorDatos.fromJson(const {}).cambiaVista, isFalse);
  });

  testWidgets('sin datos del servidor la pieza queda igual y no se toca', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const Pieza(id: 'prueba.nada', child: Text('Hola'))),
    );
    expect(find.text('Hola'), findsOneWidget);
    Finder dentro(Type t) =>
        find.descendant(of: find.byType(Pieza), matching: find.byType(t));
    expect(dentro(GestureDetector), findsNothing);
    expect(dentro(Transform), findsNothing);
  });

  testWidgets('el servidor la agranda, la esconde o la hace tocable', (
    tester,
  ) async {
    final visitados = <String>[];
    Destinos.abrir = (destino) async => visitados.add(destino);
    addTearDown(() => Destinos.abrir = null);
    Interfaz.instance.usar({
      'botones': {
        'prueba.grande': {'escala': 1.5, 'accion': 'tienda'},
        'prueba.fuera': {'oculto': true},
      },
    });
    await tester.pumpWidget(
      _app(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Pieza(id: 'prueba.grande', child: Text('Grande')),
            Pieza(id: 'prueba.fuera', child: Text('Fuera')),
          ],
        ),
      ),
    );
    expect(find.text('Fuera'), findsNothing);
    final escala = tester.widget<Transform>(
      find
          .ancestor(of: find.text('Grande'), matching: find.byType(Transform))
          .first,
    );
    expect(escala.transform.getMaxScaleOnAxis(), closeTo(1.5, 0.001));
    await tester.tap(find.text('Grande'));
    await tester.pump();
    expect(visitados, ['tienda']);
  });

  testWidgets('una pieza que late anima sin romper', (tester) async {
    Interfaz.instance.usar({
      'botones': {
        'prueba.late': {'latido': 0.1, 'girando': 3},
      },
    });
    await tester.pumpWidget(
      _app(const Pieza(id: 'prueba.late', child: Text('Late'))),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Late'), findsOneWidget);
    await tester.pumpWidget(_app(const SizedBox()));
  });
}
