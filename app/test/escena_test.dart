import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/core/accessories/accessory_catalog.dart';
import 'package:ovejita_biblica/core/mascot/mascot_mood.dart';
import 'package:ovejita_biblica/features/mascot/ovejita_escena.dart';

/// La ovejita con túnica (reemplaza la panza), algo en la mano, su estante
/// con tesoros y una canasta al lado se arma sin errores. Con OVI_CAPTURA,
/// guarda la imagen para mirarla.
void main() {
  testWidgets('la escena de la ovejita se arma con todo puesto', (t) async {
    const acc = '../accesorios';
    final secciones = (await t.runAsync(
      () => AccessoryCatalog.load(bundle: rootBundle),
    ))!;
    Accessory a(
      String id,
      String lugar,
      String img,
      double w,
      double h, {
      double x = 450,
      double y = 600,
      double ancho = 400,
      Map<String, dynamic> datos = const {},
    }) => Accessory(
      id: id,
      name: id,
      slot: lugar,
      image: '$acc/$img',
      width: w,
      height: h,
      x: x,
      y: y,
      w: ancho,
      datos: datos,
    );
    AccessoryCatalog.usar(
      AccessoryCatalog(secciones.slots, [
        a('tunica', 'cuerpo', 'cuerpo/tunica-blanca.png', 573, 623),
        a(
          'bandera',
          'mano',
          'mano/bloqueados/zona-7/banderita.png',
          300,
          380,
          x: 850,
          y: 780,
          ancho: 230,
        ),
        a(
          'estante',
          'estante',
          'estante/tienda/estante-06.png',
          640,
          471,
          datos: {
            'lugares': {
              'columnas': 3,
              'filas': 2,
              'x0': 0.07,
              'y0': 0.1,
              'x1': 0.93,
              'y1': 0.9,
            },
          },
        ),
        a(
          'lampara',
          'tesoro',
          'tesoro/bloqueados/zona-5/lampara.png',
          300,
          200,
        ),
        a(
          'olivo',
          'tesoro',
          'tesoro/bloqueados/zona-2/rama-olivo.png',
          300,
          300,
        ),
        a(
          'canasta',
          'suelo',
          'suelo/bloqueados/zona-13/canasta-panes-peces.png',
          300,
          300,
        ),
      ]),
    );
    final llave = GlobalKey();
    await t.binding.setSurfaceSize(const Size(700, 700));
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: const Color(0xFF283864),
          body: Center(
            child: RepaintBoundary(
              key: llave,
              child: const OvejitaEscena(
                characterId: 'ovejita',
                mood: MascotMood.happy,
                size: 360,
                accessories: {
                  'cuerpo': 'tunica',
                  'mano': 'bandera',
                  'estante': 'estante',
                  'tesoro:0': 'lampara',
                  'tesoro:4': 'olivo',
                  'suelo': 'canasta',
                },
              ),
            ),
          ),
        ),
      ),
    );
    await t.runAsync(() async {
      for (var i = 0; i < 30; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await t.pump(const Duration(milliseconds: 16));
      }
    });
    expect(t.takeException(), isNull);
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
