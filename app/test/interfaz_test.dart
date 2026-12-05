import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Todo texto y botón que la app deja cambiar desde el servidor está en
/// contenido/…/interfaz.json (si falta, correr scripts/interfaz_inventario.py).
void main() {
  test('interfaz.json tiene todos los textos, botones y pantallas', () {
    final json = jsonDecode(
      File('../contenido/recursos/assets/interfaz/interfaz.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    final textos = (json['textos'] as Map).keys.toSet();
    final botones = (json['botones'] as Map).keys.toSet();
    final claves = <String>{};
    final ids = <String>{};
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final s = f.readAsStringSync();
      claves.addAll(
        RegExp(r"Interfaz\.[tf]\(\s*'([\w.]+)'")
            .allMatches(s)
            .map((m) => m[1]!),
      );
      ids.addAll(
        RegExp(
          r"(?:AppButton\(\s*id:|BotonServidor\(\s*id:|Pieza\(\s*id:|_action\(|_boton\()\s*'([\w.]+)'",
        ).allMatches(s).map((m) => m[1]!),
      );
    }
    expect(claves.difference(textos), isEmpty, reason: 'textos sin anotar');
    expect(ids.difference(botones), isEmpty, reason: 'botones sin anotar');
  });
}
