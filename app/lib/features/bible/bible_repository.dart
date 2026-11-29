import 'dart:convert';

import 'package:flutter/services.dart';

/// Traducción incluida en la app. Para sumar otra, agregar su carpeta en
/// `assets/biblia/<id>/` (con tool/convertir_biblia.py) y una entrada aquí.
class BibleTranslation {
  const BibleTranslation({
    required this.id,
    required this.name,
    required this.abbreviation,
    required this.credit,
  });

  final String id;
  final String name;
  final String abbreviation;

  /// Texto de atribución que pide la licencia.
  final String credit;

  static const vbl = BibleTranslation(
    id: 'vbl',
    name: 'Versión Biblia Libre',
    abbreviation: 'VBL',
    credit:
        'Versión Biblia Libre (VBL). Copyright © 2025 Jonathan Gallagher. '
        'Traducción: Jonathan Gallagher y Shelly Barrios de Avila. '
        'Colaboradores: Gustavo Sanabria y Rebekah Põldaas. '
        'Fuente: eBible.org y freebibleversion.org. '
        'Licencia Creative Commons Atribución-CompartirIgual 4.0 '
        '(creativecommons.org/licenses/by-sa/4.0). '
        'El texto se incluye sin cambios.',
  );
}

class BibleBook {
  const BibleBook({
    required this.id,
    required this.name,
    required this.abbreviation,
    required this.newTestament,
    required this.chapters,
  });

  final String id;
  final String name;
  final String abbreviation;
  final bool newTestament;
  final int chapters;

  factory BibleBook.fromJson(Map<String, dynamic> j) => BibleBook(
    id: j['id'] as String,
    name: j['nombre'] as String,
    abbreviation: j['abrev'] as String,
    newTestament: j['testamento'] == 'NT',
    chapters: (j['capitulos'] as num).toInt(),
  );
}

class BibleVerse {
  const BibleVerse(this.number, this.text);

  final int number;
  final String text;
}

/// Lee la Biblia desde los archivos de la app (funciona sin conexión).
class BibleRepository {
  BibleRepository({
    this.translation = BibleTranslation.vbl,
    AssetBundle? bundle,
  }) : _bundle = bundle ?? rootBundle;

  final BibleTranslation translation;
  final AssetBundle _bundle;

  static final Map<String, List<BibleBook>> _indexCache = {};
  static final Map<String, List<List<BibleVerse>>> _bookCache = {};

  String get _base => 'assets/biblia/${translation.id}';

  Future<List<BibleBook>> books() async {
    final cached = _indexCache[translation.id];
    if (cached != null) return cached;
    final raw =
        jsonDecode(await _bundle.loadString('$_base/libros.json')) as List;
    final list = raw
        .map((e) => BibleBook.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return _indexCache[translation.id] = list;
  }

  Future<BibleBook?> book(String id) async {
    for (final b in await books()) {
      if (b.id == id) return b;
    }
    return null;
  }

  /// Versículos de un capítulo (empieza en 1).
  Future<List<BibleVerse>> chapter(String bookId, int chapter) async {
    final key = '${translation.id}/$bookId';
    var chapters = _bookCache[key];
    if (chapters == null) {
      final data = jsonDecode(
        await _bundle.loadString('$_base/$bookId.json'),
      ) as Map<String, dynamic>;
      chapters = [
        for (final ch in data['capitulos'] as List)
          [
            for (final v in ch as List)
              BibleVerse((v as List)[0] as int, v[1] as String),
          ],
      ];
      _bookCache[key] = chapters;
    }
    if (chapter < 1 || chapter > chapters.length) return const [];
    return chapters[chapter - 1];
  }
}
