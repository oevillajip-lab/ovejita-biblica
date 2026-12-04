import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/features/album/album_datos.dart';

Map<String, dynamic> _json(String ruta) =>
    jsonDecode(File('../contenido/$ruta').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  final album = _json('recursos/assets/album/album.json');
  final fichas = _json('recursos/assets/album/fichas.json');
  final datos = AlbumDatos.desdeJson(album, fichas);

  test('el álbum trae sus pestañas', () {
    expect(
      datos.pestanas.map((p) => p.tipo),
      containsAll(['personajes', 'historias', 'accesorios', 'numeros']),
    );
    expect(datos.porPagina, greaterThan(0));
    expect(datos.columnas, greaterThan(0));
  });

  test('cada personaje y cada accesorio tiene su ficha', () {
    final personajes =
        (_json('recursos/assets/personajes/personajes.json')['personajes']
                as List)
            .map((p) => (p as Map)['id'] as String);
    for (final id in personajes) {
      expect(datos.personajes[id]?.texto, isNotEmpty, reason: id);
    }
    // El texto de cada accesorio va en contenido/accesorios.json (o, en los
    // viejos, en fichas.json).
    final accesorios = (jsonDecode(
      File('../contenido/accesorios.json').readAsStringSync(),
    ) as List).cast<Map>();
    for (final a in accesorios) {
      final texto = '${a['texto'] ?? datos.accesorios[a['id']] ?? ''}';
      expect(texto, isNotEmpty, reason: '${a['id']}');
    }
  });
}
