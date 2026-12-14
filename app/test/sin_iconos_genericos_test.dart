import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Cada cosa del juego (estrella, corazón, reloj, candado, copa, racha,
/// check, cruz...) tiene UN solo dibujo: IconoJuego (docs/iconos.md). Nunca un
/// ícono de Android, un emoji ni un símbolo de texto en su lugar.
void main() {
  test('no hay íconos de Android ni símbolos de texto de la economía', () {
    final ic = RegExp(
      r'Icons\.(favorite|star|timer|schedule|emoji_events|workspace_premium|'
      r'lock|local_fire_department|pets|spa|check_circle|cancel)',
    );
    final simbolos = RegExp('[★☆✦✔✖🔥🔒🐾🌱♥♀♂⌛]');
    final usos = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final lineas = f.readAsLinesSync();
      for (var i = 0; i < lineas.length; i++) {
        final l = lineas[i].trim();
        if (l.startsWith('//')) continue;
        if (ic.hasMatch(l) || simbolos.hasMatch(l)) {
          usos.add('${f.path}:${i + 1}: $l');
        }
      }
    }
    expect(
      usos,
      isEmpty,
      reason: 'usar IconoJuego (core/ui/icono_juego.dart) en lugar de:\n'
          '${usos.join('\n')}',
    );
  });

  test('cada dibujo de IconoJuego existe en el contenido', () {
    final texto = File('lib/core/ui/icono_juego.dart').readAsStringSync();
    final ids = RegExp(r"static const \w+ = '([\w-]+)';")
        .allMatches(texto)
        .map((m) => m.group(1)!)
        .toList();
    expect(ids, isNotEmpty);
    for (final id in ids) {
      expect(
        File('../contenido/recursos/assets/iconos/$id.png').existsSync(),
        isTrue,
        reason: 'falta assets/iconos/$id.png',
      );
    }
  });
}
