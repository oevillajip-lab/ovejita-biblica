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

  test('el álbum trae sus imágenes y sus pestañas', () {
    for (final img in [datos.tapa, datos.pagina, datos.marco]) {
      expect(
        File('../contenido/recursos/$img').existsSync(),
        isTrue,
        reason: img,
      );
    }
    expect(
      datos.pestanas.map((p) => p.tipo),
      containsAll(['personajes', 'historias', 'accesorios', 'numeros']),
    );
    expect(datos.porPagina, greaterThan(0));
  });

  test('cada personaje y cada accesorio tiene su ficha', () {
    final personajes =
        (_json('recursos/assets/personajes/personajes.json')['personajes']
                as List)
            .map((p) => (p as Map)['id'] as String);
    for (final id in personajes) {
      expect(datos.personajes[id]?.texto, isNotEmpty, reason: id);
    }
    final accesorios = (jsonDecode(
      File('../contenido/accesorios.json').readAsStringSync(),
    ) as List).map((a) => (a as Map)['id'] as String);
    for (final id in accesorios) {
      expect(datos.accesorios[id], isNotEmpty, reason: id);
    }
  });

  test('los colores de las pestañas se leen', () {
    expect(AlbumDatos.colorDeTexto('#E39B2E').toARGB32(), 0xFFE39B2E);
    expect(AlbumDatos.colorDeTexto('roto').toARGB32(), 0xFFC9A54C);
  });
}
