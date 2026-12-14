import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/core/accessories/accessory_catalog.dart';
import 'package:ovejita_biblica/core/mascot/mascot_mood.dart';
import 'package:ovejita_biblica/features/mascot/ovejita_escena.dart';
import 'package:ovejita_biblica/features/tesoros/tesoros_datos.dart';

/// La ovejita con túnica (reemplaza la panza), algo en la mano, el íconito
/// del botoncito Tesoros (que abre lo ganado) y una canasta al lado se arma sin
/// errores. Con OVI_CAPTURA, guarda la imagen para mirarla.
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
    // Las secciones tal como están en el servidor (contenido/).
    final datos = jsonDecode(
      File('../contenido/recursos/assets/accesorios/secciones.json')
          .readAsStringSync(),
    ) as Map;
    final slots = [
      for (final x in datos['secciones'] as List)
        AccessorySlot.desdeJson(Map<String, dynamic>.from(x as Map)),
    ];
    expect(slots.length, greaterThanOrEqualTo(secciones.slots.length - 2));
    final lampara = a(
      'lampara',
      'tesoro',
      'tesoro/bloqueados/zona-5/lampara.png',
      300,
      200,
    );
    final olivo = a(
      'olivo',
      'tesoro',
      'tesoro/bloqueados/zona-2/rama-olivo.png',
      300,
      300,
    );
    AccessoryCatalog.usar(
      AccessoryCatalog(slots, [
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
        lampara,
        olivo,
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
    final pantalla = GlobalKey();
    await t.binding.setSurfaceSize(const Size(700, 700));
    await t.pumpWidget(
      RepaintBoundary(
        key: pantalla,
        child: MaterialApp(
          home: Scaffold(
            backgroundColor: const Color(0xFF283864),
            body: Center(
              child: RepaintBoundary(
                key: llave,
                child: OvejitaEscena(
                  characterId: 'ovejita',
                  mood: MascotMood.happy,
                  size: 360,
                  tesoros: TesorosDe(tesoros: [lampara, olivo]),
                  accessories: const {
                    'cuerpo': 'tunica',
                    'mano': 'bandera',
                    'suelo': 'canasta',
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Future<void> esperar() => t.runAsync(() async {
      for (var i = 0; i < 30; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await t.pump(const Duration(milliseconds: 16));
      }
    });
    await esperar();
    expect(t.takeException(), isNull);
    final destino = Platform.environment['OVI_CAPTURA'];
    Future<void> capturar(GlobalKey k, String archivo) => t.runAsync(() async {
      final img =
          await (k.currentContext!.findRenderObject()! as RenderRepaintBoundary)
              .toImage();
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File(archivo).writeAsBytesSync(png!.buffer.asUint8List());
    });
    if (destino != null) await capturar(llave, destino);

    // El botoncito Tesoros: al tocarlo se ve lo ganado, en dos pestañas.
    await t.tap(find.bySemanticsLabel(RegExp('Tesoros')));
    await esperar();
    expect(t.takeException(), isNull);
    expect(find.text('Mis tesoros'), findsOneWidget);
    expect(find.text('Tesoros (2)'), findsOneWidget);
    expect(find.text('Medallas (0)'), findsOneWidget);
    if (destino != null) {
      await capturar(pantalla, destino.replaceAll('.png', '-tesoros.png'));
    }
  });
}
