import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Dart no acepta acentos ni eñes en los nombres: `final llegó = ...` falla
/// con «Illegal character '243'» y voltea el análisis entero.
///
/// Es un error fácil de cometer escribiendo en español, y el mensaje no dice
/// de qué se trata. Esta prueba lo caza antes de llegar a compilar.
void main() {
  test('ningún nombre del código lleva tilde ni eñe', () {
    final declaracion = RegExp(
      r'\b(?:final|var|const|late|int|bool|double|String|void|class|enum|'
      r'mixin|extension|typedef)\s+(\w*[áéíóúüñÁÉÍÓÚÜÑ]\w*)',
    );
    final fallas = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final lineas = f.readAsLinesSync();
      for (var i = 0; i < lineas.length; i++) {
        final l = lineas[i];
        // Los comentarios y los textos entre comillas sí pueden llevarlas.
        if (l.trimLeft().startsWith('//')) continue;
        final sinTextos = l
            .replaceAll(RegExp(r"'[^']*'"), "''")
            .replaceAll(RegExp(r'"[^"]*"'), '""');
        for (final m in declaracion.allMatches(sinTextos)) {
          fallas.add('${f.path}:${i + 1}  →  ${m.group(1)}');
        }
      }
    }
    expect(
      fallas,
      isEmpty,
      reason:
          'Nombres con tilde o eñe (Dart no los acepta):\n'
          '${fallas.join('\n')}',
    );
  });
}
