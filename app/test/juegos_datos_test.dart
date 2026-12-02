import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/content/juegos_datos.dart';
import 'package:ovejita_biblica/features/desafio/desafio_repository.dart';

const _r = '../contenido/recursos/assets/juegos';

void main() {
  test('cada dibujo que nombra juegos.json existe', () async {
    await JuegosDatos.load();
    void existe(String path) =>
        expect(File(path).existsSync(), isTrue, reason: path);
    for (final n in JuegosDatos.lista('encuentra.escondites')) {
      existe('$_r/mundo/$n.png');
    }
    for (final n in JuegosDatos.lista('encuentra.animales')) {
      existe('$_r/animales/$n.png');
    }
    for (final n in JuegosDatos.lista('encuentra.comida')) {
      existe('$_r/comida/$n.png');
    }
    for (final n in JuegosDatos.lista('figura.animales')) {
      existe('$_r/figura/a-$n.webp');
    }
    for (final l in JuegosDatos.mapa('rompecabezas_por_zona').values) {
      for (final p in (l as List).cast<String>()) {
        existe('../contenido/recursos/$p');
      }
    }
    for (final f in JuegosDatos.lista('carrera_por_defecto.fondos')) {
      existe('$_r/fondos/carrera-$f.webp');
    }
    final pisos = JuegosDatos.mapa('viajera.pisos');
    for (final t in JuegosDatos.lista('viajera.temas')) {
      existe('$_r/viaje/fondo-$t.png');
      expect(pisos.containsKey(t), isTrue, reason: t);
    }
    for (final b in pisos.keys) {
      existe('$_r/viaje/base-$b.png');
    }
    for (final e in JuegosDatos.mapa('escenas_para_armar').values) {
      existe('../contenido/recursos/${(e as Map)['fondo']}');
      for (final l in e['lugares'] as List) {
        existe('../contenido/recursos/assets/personajes/${(l as List)[0]}.png');
      }
    }
    for (final c in JuegosDatos.mapa('viajera.cielos').keys) {
      existe('$_r/viaje/cielo-$c.jpg');
    }
  });

  test('cada juego de desafío tiene portada y el dibujo existe', () async {
    await JuegosDatos.load();
    final portadas = JuegosDatos.mapa('portadas');
    for (final j in JuegoDesafio.values) {
      final ruta = portadas[j.id] as String?;
      expect(ruta, isNotNull, reason: j.id);
      // En el contenido del servidor o entre los dibujos que trae la app.
      expect(
        File('../contenido/recursos/$ruta').existsSync() ||
            File(ruta!).existsSync(),
        isTrue,
        reason: ruta,
      );
    }
  });

  test('las guías y ayudas usan dibujos que existen', () {
    final g = jsonDecode(
      File('../contenido/recursos/assets/guias/guias.json').readAsStringSync(),
    ) as Map;
    final pasos = [
      ...(g['guia_completa'] as List),
      for (final l in ((g['guias'] as Map?) ?? const {}).values)
        if (l is List) ...l,
      for (final a in (g['ayudas'] as Map).values)
        if (a is Map) ...((a['pasos'] as List?) ?? [a]),
    ];
    expect(pasos, isNotEmpty);
    for (final p in pasos) {
      for (final i in ((p as Map)['imagenes'] as List?) ?? const []) {
        if ('$i'.startsWith('icono:')) continue;
        expect(
          File('../contenido/recursos/$i').existsSync() ||
              File('$i').existsSync(),
          isTrue,
          reason: '$i',
        );
      }
    }
  });
}
