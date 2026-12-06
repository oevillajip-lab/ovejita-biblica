import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Toda ruta de dibujo que nombra el contenido tiene que existir.
///
/// Así se escapó el mapa del diluvio: se rehizo como 02-diluvio-b.webp, el
/// mapa.json se actualizó y historias.json siguió pidiendo 02-diluvio.webp.
/// Se arregla sin compilar, pero mejor no llegar al teléfono.
void main() {
  test('cada dibujo que nombra el contenido existe', () {
    final raiz = Directory('../contenido');
    final ruta = RegExp(r'assets/[A-Za-z0-9_./-]+\.(?:png|webp|jpg|jpeg|svg)');
    final faltan = <String>[];
    for (final f in raiz.listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      // Las Biblias son texto, no nombran dibujos.
      if (f.path.contains('/biblia/')) continue;
      for (final m in ruta.allMatches(f.readAsStringSync())) {
        final clave = m.group(0)!;
        // Las rutas con un hueco ({1}, $id) las arma el juego al vuelo.
        if (clave.contains(r'$') || clave.contains('{')) continue;
        final rel = clave.substring('assets/'.length);
        final existe =
            File('../contenido/recursos/assets/$rel').existsSync() ||
            File('assets/$rel').existsSync() ||
            Directory('../contenido/accesorios').existsSync() &&
                _enAccesorios(rel);
        if (!existe) faltan.add('$clave (en ${f.uri.pathSegments.last})');
      }
    }
    expect(
      faltan,
      isEmpty,
      reason: 'dibujos que el contenido nombra y no están',
    );
  });
}

/// Los accesorios viven por lugar y zona: `contenido/accesorios/<lugar>/…`
bool _enAccesorios(String rel) {
  if (!rel.startsWith('accesorios/')) return false;
  final nombre = rel.split('/').last;
  for (final f in Directory(
    '../contenido/accesorios',
  ).listSync(recursive: true)) {
    if (f is File && f.uri.pathSegments.last == nombre) return true;
  }
  return false;
}
