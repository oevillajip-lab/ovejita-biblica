import 'dart:convert';

import 'package:flutter/services.dart';

import '../../core/errores/errores.dart';
import '../../core/resources/recursos.dart';
import '../../core/settings/app_preferences.dart';

/// Una versión de la Biblia. La lista sale del contenido
/// (assets/biblia/versiones.json): se agregan, ocultan o quitan sin
/// compilar. La Biblia Libre viene además dentro de la app, como respaldo
/// para leer siempre, aunque sea la primera vez sin conexión.
class BibleTranslation {
  const BibleTranslation({
    required this.id,
    required this.name,
    required this.abbreviation,
    required this.credit,
    this.license = '',
    this.bundled = false,
  });

  final String id;
  final String name;
  final String abbreviation;

  /// Texto de atribución que pide la licencia.
  final String credit;

  /// «CC BY-SA 4.0», «Dominio público»…
  final String license;

  /// Viene dentro de la app (no hace falta descargarla).
  final bool bundled;

  /// Grupo de descarga del contenido (solo se baja si se elige).
  String get grupo => 'biblia-$id';

  factory BibleTranslation.fromJson(Map<String, dynamic> j) => BibleTranslation(
    id: j['id'] as String,
    name: j['nombre'] as String,
    abbreviation: j['sigla'] as String,
    credit: (j['credito'] as String?) ?? '',
    license: (j['licencia'] as String?) ?? '',
    bundled: j['incluida'] == true,
  );

  static const vbl = BibleTranslation(
    id: 'vbl',
    name: 'Versión Biblia Libre',
    abbreviation: 'VBL',
    license: 'CC BY-SA 4.0',
    bundled: true,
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

/// Las versiones que ofrece el juego (versiones.json del contenido).
class VersionesBiblia {
  const VersionesBiblia(this.lista, this.porDefecto);

  final List<BibleTranslation> lista;
  final String porDefecto;

  static VersionesBiblia? _cache;

  /// Solo la que viene en la app (antes de leer el contenido).
  static const respaldo = VersionesBiblia([BibleTranslation.vbl], 'vbl');

  static Future<VersionesBiblia> cargar({
    Future<String> Function()? leer,
  }) async {
    final cache = _cache;
    if (cache != null) return cache;
    final texto =
        await (leer ??
            () => Recursos.instance.texto('assets/biblia/versiones.json'))();
    final j = jsonDecode(texto) as Map<String, dynamic>;
    final lista = [
      for (final v in j['versiones'] as List)
        if ((v as Map)['activa'] != false)
          BibleTranslation.fromJson(Map<String, dynamic>.from(v)),
    ];
    // La que viene en la app nunca falta.
    if (!lista.any((t) => t.bundled)) lista.insert(0, BibleTranslation.vbl);
    return _cache = VersionesBiblia(
      lista,
      (j['por_defecto'] as String?) ?? BibleTranslation.vbl.id,
    );
  }

  /// La elegida (o la por defecto; si ya no existe, la de la app).
  BibleTranslation elegida(String? id) =>
      lista.where((t) => t.id == id).firstOrNull ??
      lista.where((t) => t.id == porDefecto).firstOrNull ??
      lista.firstWhere((t) => t.bundled, orElse: () => BibleTranslation.vbl);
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

/// Lee la Biblia: la de la app desde el APK (funciona sin conexión) y las
/// demás desde el contenido descargado.
class BibleRepository {
  BibleRepository({
    this.translation = BibleTranslation.vbl,
    AssetBundle? bundle,
  }) : _bundle = bundle ?? rootBundle;

  final BibleTranslation translation;
  final AssetBundle _bundle;

  static final Map<String, List<BibleBook>> _indexCache = {};
  static final Map<String, List<List<BibleVerse>>> _bookCache = {};

  /// La versión que eligió el jugador (o la por defecto). Si el contenido
  /// todavía no se pudo leer, la que viene en la app.
  static Future<BibleRepository> elegida(AppPreferences prefs) async {
    VersionesBiblia versiones;
    try {
      versiones = await VersionesBiblia.cargar();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'bible_repository.elegida');
      versiones = VersionesBiblia.respaldo;
    }
    final t = versiones.elegida(prefs.bibleVersion);
    // Toda la versión elegida se baja en segundo plano (para leer sin
    // conexión después).
    if (!t.bundled) Recursos.instance.desbloquear([t.grupo]);
    return BibleRepository(translation: t);
  }

  String get _base => 'assets/biblia/${translation.id}';

  Future<String> _leer(String archivo) => translation.bundled
      ? _bundle.loadString('$_base/$archivo')
      : Recursos.instance.texto('$_base/$archivo');

  Future<List<BibleBook>> books() async {
    final cached = _indexCache[translation.id];
    if (cached != null) return cached;
    final raw = jsonDecode(await _leer('libros.json')) as List;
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
      final data =
          jsonDecode(await _leer('$bookId.json')) as Map<String, dynamic>;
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
