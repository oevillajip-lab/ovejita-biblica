import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'historias.dart';

/// Historias del juego: viven en el servidor (tabla stories, desde
/// contenido/historias.json), así se suman o cambian sin compilar. Quedan
/// guardadas en el teléfono para abrir al instante.
class StoryCatalog {
  StoryCatalog._();

  static const _prefsKey = 'story_catalog_v1';

  /// Donde el teléfono guardaba antes las vistas (para todas las cuentas
  /// juntas). Se suben una vez al servidor y se borra.
  static const _seenKeyViejo = 'stories_seen_v1';
  static List<Historia> _server = const [];
  static bool _loaded = false;

  /// Historias vistas en la partida actual (las guarda el servidor).
  static Set<String> _seen = {};

  /// Avisa que se vio una historia (la app la manda al servidor).
  static void Function(String ref)? alVer;

  /// Todas las historias disponibles ahora (sin esperar).
  static List<Historia> get all => _server;

  /// Para pruebas: usa estas filas (mismo formato que contenido/historias.json).
  @visibleForTesting
  static void useRows(List<dynamic> rows) {
    _server = _parse(rows);
    _loaded = true;
  }

  static List<Historia> ofZone(String zona) =>
      all.where((h) => h.zona == zona).toList();

  /// Lee lo guardado y actualiza desde el servidor en segundo plano. Si
  /// todavía no hay nada guardado (primera vez), espera al servidor.
  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      if (saved != null) _server = _parse(jsonDecode(saved) as List);
      if (saved == null) {
        await _refresh(prefs);
      } else {
        unawaited(_refresh(prefs));
      }
    } on Object catch (error) {
      // Sin lo guardado ni el servidor se sigue con lo que haya; queda
      // anotado para saber por qué.
      debugPrint('Historias: no se pudieron leer ($error)');
    }
  }

  static Future<void> _refresh(SharedPreferences prefs) async {
    try {
      final rows = await Supabase.instance.client
          .from('stories')
          .select('zona, titulo, fondo, momentos')
          .order('sort', ascending: true);
      await prefs.setString(_prefsKey, jsonEncode(rows));
      _server = _parse(rows);
    } on Object catch (error) {
      // Sin conexión quedan las guardadas; se actualiza la próxima vez.
      debugPrint('Historias: no se pudieron actualizar ($error)');
    }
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
  /// si ya vio todas, va rotando según la parada. null si la zona no tiene
  /// historias (o todavía no se pudieron traer).
  static Future<Historia?> pickFor(String zona, int stopIndex) async {
    await load();
    final list = ofZone(zona);
    if (list.isEmpty) return null;
    final fresh = list
        .where((h) => !_seen.contains('${h.zona}|${h.titulo}'))
        .toList();
    final h = fresh.isNotEmpty ? fresh.first : list[stopIndex % list.length];
    await markSeen(h);
    return h;
  }

  /// Las vistas de la partida actual (del servidor, al entrar o al cambiar
  /// de partida).
  static void ponerVistas(Set<String> vistas) => _seen = {...vistas};

  /// Las que el teléfono tenía guardadas de antes (una sola vez: después
  /// se borran del teléfono porque quedan en el servidor).
  static Future<List<String>> tomarVistasViejas() async {
    final prefs = await SharedPreferences.getInstance();
    final viejas = prefs.getStringList(_seenKeyViejo) ?? const <String>[];
    if (viejas.isNotEmpty) await prefs.remove(_seenKeyViejo);
    return viejas;
  }

  /// Las vistas de la partida actual.
  static Set<String> get vistas => {..._seen};

  /// Si ya la vio alguna vez (en esta partida).
  static bool vista(Historia h) => _seen.contains('${h.zona}|${h.titulo}');

  /// Anota que ya la vio: la historia y sus personajes quedan en el álbum
  /// de esta partida (se guarda en el servidor).
  static Future<void> markSeen(Historia h) async {
    final key = '${h.zona}|${h.titulo}';
    if (!_seen.add(key)) return;
    alVer?.call(key);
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
