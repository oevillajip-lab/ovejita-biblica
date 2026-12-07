import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/accessories/accessory_catalog.dart';

/// Los accesorios viven en la carpeta contenido/ (se sincroniza con el
/// servidor). Se verifica que cada uno tenga imagen en un lugar válido.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'el juego trae los lugares; los accesorios vienen del servidor',
    () async {
      final c = await AccessoryCatalog.load(bundle: _FileBundle());
      expect(c.slots.map((s) => s.id), containsAll(_lugares));
    },
  );

  test('cada accesorio de contenido/ tiene imagen en un lugar válido', () {
    final base = Directory('../contenido/accesorios');
    final pngs = base
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.png'))
        .toList();
    expect(pngs.length, greaterThan(20));
    final ids = <String>{};
    final extras = <String, String>{};
    for (final f in pngs) {
      final rel = f.path.substring(base.path.length + 1).split('/');
      expect(_lugares, contains(rel.first), reason: f.path);
      if (rel.length > 2) {
        expect(_carpetas, contains(rel[1]), reason: f.path);
      }
      final nombre = rel.last.replaceAll('.png', '');
      // <id>--sola, <id>--espalda, <id>--<pieza>: imágenes extra.
      if (nombre.contains('--')) {
        extras[nombre] = nombre.split('--').first;
        continue;
      }
      expect(ids.add(nombre), isTrue, reason: 'id repetido: $nombre');
    }
    for (final e in extras.entries) {
      expect(
        ids,
        contains(e.value),
        reason: 'imagen extra sin su accesorio: ${e.key}',
      );
    }
    final manifest = jsonDecode(
      File('../contenido/accesorios.json').readAsStringSync(),
    ) as List;
    for (final m in manifest) {
      final id = (m as Map)['id'] as String;
      final apagado = m['activo'] == false;
      expect(ids.contains(id) || apagado, isTrue, reason: 'sin imagen: $id');
      expect('${m['texto'] ?? ''}', isNotEmpty, reason: 'sin explicación: $id');
    }
  });

  test(
    'las secciones calzan con el personaje y los estantes tienen lugares',
    () {
      final secciones = (_secciones()['secciones'] as List).cast<Map>();
      final armado = jsonDecode(
        File(
          '../contenido/recursos/assets/characters/ovejita/piezas/armado.json',
        ).readAsStringSync(),
      ) as Map;
      final piezas = {
        for (final l in armado['layers'] as List) (l as Map)['id'],
      };
      final ganchos = jsonEncode(armado['esqueleto']);
      for (final s in secciones) {
        final sec = AccessorySlot.desdeJson(Map<String, dynamic>.from(s));
        expect(
          s['modo'] == null ||
              ModoSeccion.values.any((m) => m.name == s['modo']),
          isTrue,
          reason: '${s['id']}: modo desconocido',
        );
        if (sec.modo == ModoSeccion.reemplaza) {
          expect(piezas, contains(sec.pieza), reason: '${sec.id}: pieza');
        }
        if (sec.modo == ModoSeccion.encima || sec.modo == ModoSeccion.mano) {
          expect(
            ganchos,
            contains('@acc:${sec.id}'),
            reason: '${sec.id}: sin gancho en armado.json',
          );
        }
      }
      final estantes = {
        for (final s in secciones)
          if (s['modo'] == 'estante') s['id'],
      };
      final manifest = jsonDecode(
        File('../contenido/accesorios.json').readAsStringSync(),
      ) as List;
      final carpetaDe = <String, String>{
        for (final f
            in Directory('../contenido/accesorios')
                .listSync(recursive: true)
                .whereType<File>()
                .where(
                  (f) => f.path.endsWith('.png') && !f.path.contains('--'),
                ))
          f.path.split('/').last.replaceAll('.png', ''): f.path
              .split('contenido/accesorios/')
              .last
              .split('/')
              .first,
      };
      for (final m in manifest.cast<Map>()) {
        if (!estantes.contains(carpetaDe[m['id']])) continue;
        final l = Accessory.fromJson({
          'id': m['id'],
          'nombre': '',
          'lugar': 'estante',
          'imagen': '',
          'ancho': 1,
          'alto': 1,
          'x': 0,
          'y': 0,
          'w': 1,
          'datos': m,
        }).lugares;
        expect(l, isNotNull, reason: '${m['id']}: sin lugares');
        expect(l!.total, greaterThan(0));
      }
    },
  );

  // Una medalla se gana y queda: no se viste, no se elige y no se guarda.
  // Si alguien la vuelve a poner en una sección que se lleva puesta, se
  // dibuja sobre la ovejita (salió como bufanda una vez) y queda mal.
  group('las medallas no son ropa', () {
    final medalla = (_secciones()['secciones'] as List)
        .cast<Map>()
        .where((s) => s['id'] == 'medalla')
        .firstOrNull;

    test('existe la sección de las medallas', () {
      expect(medalla, isNotNull, reason: 'falta la sección medalla');
    });

    test('no tiene pestaña en el armario', () {
      expect(
        medalla!['visible'],
        isFalse,
        reason: 'las medallas no se eligen: la sección va invisible',
      );
    });

    test('su modo no se lleva puesto', () {
      expect(
        ModoSeccion.de(medalla!['modo']).vestido,
        isFalse,
        reason: 'con un modo que se viste, la medalla se dibuja encima',
      );
    });

    test('cada medalla de contenido/ está en su sección', () {
      final fuera = <String>[];
      for (final f in Directory(
        '../contenido/accesorios',
      ).listSync(recursive: true).whereType<File>()) {
        final nombre = f.uri.pathSegments.last;
        if (!nombre.startsWith('medalla-') || !nombre.endsWith('.png')) {
          continue;
        }
        final lugar = f.path.split('accesorios/').last.split('/').first;
        if (lugar != 'medalla') fuera.add('$lugar/$nombre');
      }
      expect(fuera, isEmpty, reason: 'medallas fuera de su sección: $fuera');
    });
  });
}

Map<String, dynamic> _secciones() => jsonDecode(
  File('../contenido/recursos/assets/accesorios/secciones.json')
      .readAsStringSync(),
) as Map<String, dynamic>;

final _lugares = [
  for (final s in _secciones()['secciones'] as List) (s as Map)['id'] as String,
];

const _carpetas = ['bloqueados', 'tienda', 'especiales', 'eventos'];

class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(await File(key).readAsBytes());
}
