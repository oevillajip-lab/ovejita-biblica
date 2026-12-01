import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/sound/sonidos.dart';

void main() {
  final juego = jsonDecode(
    File('assets/sonidos/sonidos.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final servidor = jsonDecode(
    File('../contenido/recursos/assets/sonidos/sonidos.json')
        .readAsStringSync(),
  ) as Map<String, dynamic>;

  test('cada sonido de la lista viene instalado en el juego', () {
    for (final e in (juego['eventos'] as Map<String, dynamic>).entries) {
      final a = AjusteSonido.desdeJson(
        Map<String, dynamic>.from(e.value as Map),
      );
      expect(
        File('assets/sonidos/${a.archivo}').existsSync(),
        isTrue,
        reason: e.key,
      );
    }
  });

  test('la lista del servidor nombra sonidos que existen', () {
    for (final e in (servidor['eventos'] as Map<String, dynamic>).entries) {
      final archivo = (e.value as Map)['archivo'] as String;
      expect(
        File('assets/sonidos/$archivo').existsSync() ||
            File('../contenido/recursos/assets/sonidos/$archivo').existsSync(),
        isTrue,
        reason: e.key,
      );
    }
  });

  test('los ajustes raros se acomodan a valores válidos', () {
    final a = AjusteSonido.desdeJson({
      'archivo': 'x.ogg',
      'volumen': 7,
      'velocidad': 0,
      'desde': -3,
    });
    expect(a.volumen, 1);
    expect(a.velocidad, 0.25);
    expect(a.desde, 0);
    expect(a.activo, isTrue);
  });
}
