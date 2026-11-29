import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/accessories/accessory_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('cada accesorio tiene su imagen y un lugar válido', () async {
    final c = await AccessoryCatalog.load();
    final slots = c.slots.map((s) => s.id).toSet();
    expect(c.items.length, greaterThan(20));
    for (final a in c.items) {
      expect(slots, contains(a.slot), reason: a.id);
      expect(File(a.image).existsSync(), isTrue, reason: a.image);
    }
  });
}
