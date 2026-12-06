import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// En Ajustes el renglón de la cuenta sale de la lista al cerrar sesión. Sin
/// `key`, Flutter reempareja los renglones por posición y la marca de tinta
/// de «Cerrar sesión» queda dibujada sobre «Borrar mi cuenta».
///
/// Esta prueba cuida que ningún renglón de esa lista se quede sin clave.
void main() {
  test('todos los renglones de Ajustes llevan key', () {
    final texto = File('lib/features/settings/settings_screen.dart')
        .readAsStringSync();
    final lineas = texto.split('\n');
    final sinClave = <int>[];
    for (var i = 0; i < lineas.length; i++) {
      if (lineas[i].trim() != 'ListTile(') continue;
      // La clave va en la primera línea del renglón.
      final siguiente = i + 1 < lineas.length ? lineas[i + 1].trim() : '';
      if (!siguiente.startsWith('key:')) sinClave.add(i + 1);
    }
    expect(
      sinClave,
      isEmpty,
      reason:
          'Renglones de Ajustes sin key en las líneas $sinClave: al cerrar '
          'sesión la marca de un renglón se dibuja sobre el de abajo.',
    );
  });
}
