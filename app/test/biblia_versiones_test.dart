import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:ovejita_biblica/features/bible/bible_repository.dart';

const _contenido = '../contenido/recursos/assets/biblia';

void main() {
  test(
    'cada versión del contenido está completa y usa los mismos libros',
    () async {
      final versiones = await VersionesBiblia.cargar(
        leer: () => File('$_contenido/versiones.json').readAsString(),
      );
      expect(versiones.lista.where((t) => t.bundled).length, 1);
      final base = jsonDecode(
        File('assets/biblia/vbl/libros.json').readAsStringSync(),
      ) as List;
      final ids = [for (final b in base) (b as Map)['id']];
      for (final t in versiones.lista.where((t) => !t.bundled)) {
        final libros = jsonDecode(
          File('$_contenido/${t.id}/libros.json').readAsStringSync(),
        ) as List;
        // Mismos libros y en el mismo orden: las marcas valen para todas.
        expect([for (final b in libros) (b as Map)['id']], ids, reason: t.id);
        for (final id in ids) {
          expect(
            File('$_contenido/${t.id}/$id.json').existsSync(),
            isTrue,
            reason: '${t.id}/$id',
          );
        }
        expect(t.credit, isNotEmpty, reason: t.id);
        expect(t.license, isNotEmpty, reason: t.id);
      }
    },
  );

  test('si la elegida ya no existe, se usa la por defecto o la de la app', () {
    const otra = BibleTranslation(
      id: 'nbv',
      name: 'Nueva Biblia Viva',
      abbreviation: 'NBV',
      credit: 'c',
    );
    const v = VersionesBiblia([BibleTranslation.vbl, otra], 'nbv');
    expect(v.elegida('nbv').id, 'nbv');
    expect(v.elegida(null).id, 'nbv');
    expect(v.elegida('borrada').id, 'nbv');
    const sinDefecto = VersionesBiblia([BibleTranslation.vbl], 'borrada');
    expect(sinDefecto.elegida(null).id, 'vbl');
  });
}
