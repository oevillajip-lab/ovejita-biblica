import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'historias.dart';

/// Historias del juego: las que trae la app más las que se cargan en el
/// servidor (tabla stories), así se suman historias nuevas sin compilar.
/// Lo del servidor queda guardado en el teléfono para abrir al instante.
class StoryCatalog {
  StoryCatalog._();

  static const _prefsKey = 'story_catalog_v1';
  static const _seenKey = 'stories_seen_v1';
  static List<Historia> _server = const [];
  static bool _loaded = false;
  static Set<String> _seen = {};

  /// Todas las historias disponibles ahora (sin esperar).
  static List<Historia> get all {
    final titles = {for (final h in historias) '${h.zona}|${h.titulo}'};
    return [
      ...historias,
      for (final h in _server)
        if (!titles.contains('${h.zona}|${h.titulo}')) h,
    ];
  }

  static List<Historia> ofZone(String zona) =>
      all.where((h) => h.zona == zona).toList();

  /// Lee lo guardado y actualiza desde el servidor en segundo plano.
  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      if (saved != null) _server = _parse(jsonDecode(saved) as List);
      _seen = (prefs.getStringList(_seenKey) ?? const <String>[]).toSet();
      unawaited(_refresh(prefs));
    } catch (_) {}
  }

  static Future<void> _refresh(SharedPreferences prefs) async {
    try {
      final rows = await Supabase.instance.client
          .from('stories')
          .select('zona, titulo, fondo, momentos')
          .order('sort');
      await prefs.setString(_prefsKey, jsonEncode(rows));
      _server = _parse(rows);
    } catch (_) {}
  }

  static List<Historia> _parse(List rows) => [
    for (final r in rows)
      Historia(
        r['zona'] as String,
        r['titulo'] as String,
        r['fondo'] as String,
        [
          for (final m in r['momentos'] as List)
            Momento(
              m['texto'] as String,
              quien: m['quien'] as String?,
              fondo: m['fondo'] as String?,
            ),
        ],
      ),
  ];

  /// Historia para una parada: primero una de la zona que no haya visto;
  /// si ya vio todas, va rotando según la parada.
  static Future<Historia> pickFor(String zona, int stopIndex) async {
    final list = ofZone(zona);
    if (list.isEmpty) return historias.first;
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getStringList(_seenKey) ?? const <String>[];
      final fresh = list
          .where((h) => !seen.contains('${h.zona}|${h.titulo}'))
          .toList();
      final h = fresh.isNotEmpty ? fresh.first : list[stopIndex % list.length];
      await markSeen(h);
      return h;
    } catch (_) {
      return list[stopIndex % list.length];
    }
  }

  static Future<void> markSeen(Historia h) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getStringList(_seenKey)?.toList() ?? <String>[];
      final key = '${h.zona}|${h.titulo}';
      seen.remove(key);
      seen.add(key);
      _seen = seen.toSet();
      await prefs.setStringList(_seenKey, seen);
    } catch (_) {}
  }

  /// ¿Ya está desbloqueada? Las historias de cada zona se abren de a una
  /// según las paradas completadas en esa zona (dato del servidor, así se
  /// conserva al cambiar de teléfono), o al verla en una parada.
  ///
  /// [stopsByZone]: paradas de cada zona, en el orden del mapa.
  static bool isUnlocked(
    Historia h,
    Map<String, int> stopsByZone,
    int stopsDone,
  ) {
    if (_seen.contains('${h.zona}|${h.titulo}')) return true;
    var start = 0;
    for (final MapEntry(key: zona, value: n) in stopsByZone.entries) {
      if (zona == h.zona) {
        final list = ofZone(zona);
        final j = list.indexWhere(
          (x) => x.zona == h.zona && x.titulo == h.titulo,
        );
        if (j < 0 || n == 0) return false;
        final need = start + ((j + 1) * n / list.length).ceil();
        return stopsDone >= need;
      }
      start += n;
    }
    return false;
  }
}
