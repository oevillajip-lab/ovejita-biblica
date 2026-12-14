import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Todos los avisos del juego salen arriba, con el diseño del juego
/// (showGameToast). Nunca la barra de abajo de Flutter.
void main() {
  test('ninguna pantalla usa avisos de abajo (SnackBar)', () {
    final usos = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final texto = f.readAsStringSync();
      if (texto.contains('SnackBar') || texto.contains('MaterialBanner')) {
        usos.add(f.path);
      }
    }
    expect(usos, isEmpty, reason: 'usar showGameToast en lugar de $usos');
  });
}
