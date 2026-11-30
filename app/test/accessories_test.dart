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
    for (final f in pngs) {
      final rel = f.path.substring(base.path.length + 1).split('/');
      expect(_lugares, contains(rel.first), reason: f.path);
      if (rel.length > 2) {
        expect(rel[1], 'bloqueados', reason: f.path);
      }
      final id = rel.last.replaceAll('.png', '');
      expect(ids.add(id), isTrue, reason: 'id repetido: $id');
    }
    final manifest = jsonDecode(
      File('../contenido/accesorios.json').readAsStringSync(),
    ) as List;
    for (final m in manifest) {
      final id = (m as Map)['id'] as String;
      final apagado = m['activo'] == false;
      expect(ids.contains(id) || apagado, isTrue, reason: 'sin imagen: $id');
    }
  });
}

const _lugares = ['cabeza', 'ojos', 'cuello', 'cuerpo', 'espalda', 'mano'];

class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(await File(key).readAsBytes());
}
