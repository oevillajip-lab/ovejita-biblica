import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// El proyecto usa `package:material_ui/material_ui.dart`, que ya trae los
/// widgets de material. Importar además `package:flutter/material.dart` deja
/// `Colors`, `Dialog` y `showDialog` definidos dos veces y el análisis se
/// cae con `ambiguous_import` en cada uso: un archivo nuevo rompe la
/// compilación entera.
///
/// El analizador lo caza, pero recién en el CI. Esta prueba lo caza acá.
void main() {
  test('nadie importa package:flutter/material.dart', () {
    final fallas = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final lineas = f.readAsLinesSync();
      for (var i = 0; i < lineas.length; i++) {
        if (lineas[i].startsWith("import 'package:flutter/material.dart'")) {
          fallas.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(
      fallas,
      isEmpty,
      reason:
          'Va material_ui en su lugar (trae los mismos widgets):\n'
          '${fallas.join('\n')}',
    );
  });
}
