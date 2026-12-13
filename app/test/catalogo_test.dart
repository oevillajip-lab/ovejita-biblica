import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Cada juego se escribe una sola vez y se abre solo por el catálogo
/// (lib/games/catalogo.dart). Si una pantalla crea un juego por su cuenta
/// (como pasaba con desafíos y paradas), ese lugar no se entera cuando el
/// juego pasa a HTML en el servidor: hay que compilar para cambiarlo. Esta
/// prueba falla apenas pasa eso.
void main() {
  final archivos = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();
  String norm(String p) => p.replaceAll(r'\', '/');

  // Los juegos: widgets que viven en lib/games/<juego>/ y se llaman «…Game»,
  // más el visor de juegos HTML.
  final juegos = <String, String>{'JuegoWeb': 'lib/games/web/'};
  final clase = RegExp(
    r'^class (\w+Game) extends State(ful|less)Widget',
    multiLine: true,
  );
  for (final f in archivos) {
    final p = norm(f.path);
    final m = RegExp(r'^lib/games/(\w+)/').firstMatch(p);
    if (m == null) continue;
    for (final c in clase.allMatches(f.readAsStringSync())) {
      juegos[c.group(1)!] = 'lib/games/${m.group(1)}/';
    }
  }

  test('hay juegos para revisar', () {
    expect(juegos.length, greaterThan(5));
  });

  test('ningún juego se crea fuera del catálogo', () {
    final fuera = <String>[];
    for (final f in archivos) {
      final p = norm(f.path);
      if (p == 'lib/games/catalogo.dart') continue;
      final texto = f.readAsStringSync();
      for (final MapEntry(key: nombre, value: carpeta) in juegos.entries) {
        // Su propia carpeta lo puede usar (es el juego mismo).
        if (p.startsWith(carpeta)) continue;
        final uso = RegExp('(?<![\\w.])(const\\s+)?$nombre\\(');
        for (final m in uso.allMatches(texto)) {
          final linea = texto.substring(0, m.start).split('\n').length;
          fuera.add('$p:$linea crea $nombre');
        }
      }
    }
    expect(
      fuera,
      isEmpty,
      reason:
          'Los juegos se abren con CatalogoJuegos.abrir(id, partida), '
          'nunca creándolos a mano.',
    );
  });
}
