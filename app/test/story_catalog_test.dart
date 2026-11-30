import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/content/story_catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Las historias del servidor salen de contenido/historias.json.
  setUpAll(() {
    StoryCatalog.useRows(
      jsonDecode(File('../contenido/historias.json').readAsStringSync())
          as List,
    );
  });

  // Paradas por zona en el orden del mapa (solo las primeras dos).
  const stops = {'eden': 6, 'diluvio': 6};

  test('las historias de una zona se abren al avanzar en esa zona', () {
    final eden = StoryCatalog.ofZone('eden');
    expect(eden, isNotEmpty);
    final first = eden.first;
    expect(StoryCatalog.isUnlocked(first, stops, 0), isFalse);
    expect(StoryCatalog.isUnlocked(first, stops, 6), isTrue);
  });

  test('las de la zona siguiente cuentan desde el final de la anterior', () {
    final diluvio = StoryCatalog.ofZone('diluvio');
    expect(diluvio, isNotEmpty);
    final last = diluvio.last;
    expect(StoryCatalog.isUnlocked(last, stops, 6), isFalse);
    expect(StoryCatalog.isUnlocked(last, stops, 12), isTrue);
  });

  test('vista la historia, se abre con sus personajes', () async {
    SharedPreferences.setMockInitialValues({});
    final creacion = StoryCatalog.ofZone('eden')
        .firstWhere((h) => h.titulo == 'La creación');
    expect(creacion.personajes, containsAll(['adan', 'eva']));
    expect(StoryCatalog.isUnlocked(creacion, stops, 0), isFalse);
    await StoryCatalog.markSeen(creacion);
    expect(StoryCatalog.isUnlocked(creacion, stops, 0), isTrue);
  });
}
