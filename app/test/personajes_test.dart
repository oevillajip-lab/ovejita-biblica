import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/content/personajes.dart';

const _base = '../contenido/recursos/';

void main() {
  test('cada personaje tiene imagen, nombre y una zona del mapa', () async {
    await Personajes.load();
    final mapa = jsonDecode(
      File('${_base}assets/mapa/mapa.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final zonas = {for (final z in mapa['zonas'] as List) (z as Map)['id']};
    expect(personajes.length, greaterThan(40));
    final ids = <String>{};
    for (final p in personajes) {
      expect(ids.add(p.id), isTrue, reason: 'repetido: ${p.id}');
      expect(p.nombre, isNotEmpty);
      expect(File('$_base${p.imagen}').existsSync(), isTrue, reason: p.imagen);
      expect(zonas, contains(p.zona), reason: p.id);
    }
    expect(personajes.where((p) => p.paraChicos).length, greaterThan(2));
  });

  test('cada escena tiene su imagen', () async {
    await Personajes.load();
    expect(escenas, isNotEmpty);
    for (final id in escenas.keys) {
      expect(
        File('${_base}assets/escenas/$id.jpg').existsSync(),
        isTrue,
        reason: id,
      );
    }
  });
}
