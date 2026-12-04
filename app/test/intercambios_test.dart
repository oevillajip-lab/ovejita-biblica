import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/core/sound/sonidos.dart';
import 'package:ovejita_biblica/features/intercambios/cruce.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ovejita_biblica/features/intercambios/intercambios_datos.dart';

Map<String, dynamic> _t(String estado, String soy, {bool regalo = false}) => {
  'id': 7,
  'estado': estado,
  'regalo': regalo,
  'soy': soy,
  'de': {
    'user_id': 'a',
    'nombre': 'Ozz',
    'personaje': 'ovejita',
    'color': null,
  },
  'para': {'user_id': 'b', 'nombre': 'Lía', 'personaje': 'ovejito'},
  'ofrece': {
    'id': 'gafas-sol',
    'nombre': 'Gafas de sol',
    'imagen': '../accesorios/ojos/gafas-sol.png',
  },
  'pide': estado == 'ofrecido'
      ? null
      : {
          'id': 'gafas-corazon',
          'nombre': 'Gafas corazón',
          'imagen': '../accesorios/ojos/bloqueados/zona-2/gafas-corazon.png',
        },
};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // Sin parlantes en las pruebas.
    Sonidos.instance.encendidos = () => false;
  });

  test('a quién le toca responder', () {
    expect(Intercambio.desdeJson(_t('ofrecido', 'para')).meToca, isTrue);
    expect(Intercambio.desdeJson(_t('ofrecido', 'de')).meToca, isFalse);
    expect(Intercambio.desdeJson(_t('contraoferta', 'de')).meToca, isTrue);
    expect(Intercambio.desdeJson(_t('contraoferta', 'para')).meToca, isFalse);
    final hecho = Intercambio.desdeJson(_t('hecho', 'para'));
    expect(hecho.abierto, isFalse);
    expect(hecho.otro.nombre, 'Ozz');
  });

  testWidgets('la animación del cruce se arma con las dos caritas', (t) async {
    final llave = GlobalKey();
    await t.binding.setSurfaceSize(const Size(420, 520));
    await t.pumpWidget(
      RepaintBoundary(
        key: llave,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => mostrarCruce(
                    context,
                    Intercambio.desdeJson(_t('hecho', 'de')),
                  ),
                  child: const Text('ver'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('ver'));
    await t.runAsync(() async {
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await t.pump(const Duration(milliseconds: 80));
      }
    });
    expect(t.takeException(), isNull);
    expect(find.text('¡Intercambio hecho!'), findsOneWidget);
    final destino = Platform.environment['OVI_CAPTURA'];
    if (destino != null) {
      await t.runAsync(() async {
        final img =
            await (llave.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File(destino).writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
  });
}
