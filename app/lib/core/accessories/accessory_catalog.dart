import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../errores/errores.dart';

/// Un accesorio del armario (gorro, gafas, bufanda...).
class Accessory {
  const Accessory({
    required this.id,
    required this.name,
    required this.slot,
    required this.image,
    required this.width,
    required this.height,
    required this.x,
    required this.y,
    required this.w,
    this.zone = 0,
  });

  /// Zona del mapa que lo regala al completarse (0 = libre desde el inicio).
  final int zone;

  final String id;
  final String name;

  /// Lugar del personaje: cabeza, ojos, cuello, cuerpo, espalda o mano.
  final String slot;
  final String image;

  /// Tamaño natural de la imagen (para la proporción).
  final double width;
  final double height;

  /// Centro y ancho sobre el lienzo del personaje (900 × 1260).
  final double x;
  final double y;
  final double w;

  /// Se dibuja detrás del cuerpo (mochila, capa).
  bool get behind => slot == 'espalda';

  factory Accessory.fromJson(Map<String, dynamic> j) => Accessory(
    id: j['id'] as String,
    name: j['nombre'] as String,
    slot: j['lugar'] as String,
    image: j['imagen'] as String,
    width: (j['ancho'] as num).toDouble(),
    height: (j['alto'] as num).toDouble(),
    x: (j['x'] as num).toDouble(),
    y: (j['y'] as num).toDouble(),
    w: (j['w'] as num).toDouble(),
    zone: (j['zona'] as num?)?.toInt() ?? 0,
  );
}

class AccessorySlot {
  const AccessorySlot(this.id, this.name);

  final String id;
  final String name;
}

/// Catálogo de accesorios (assets/accesorios/accesorios.json). Para sumar uno:
/// agregar su imagen en la carpeta de su lugar y una entrada en el JSON.
class AccessoryCatalog {
  const AccessoryCatalog(this.slots, this.items);

  final List<AccessorySlot> slots;
  final List<Accessory> items;

  Accessory? byId(String id) {
    for (final a in items) {
      if (a.id == id) return a;
    }
    return null;
  }

  static AccessoryCatalog? _cache;

  /// Ya cargado (o null si todavía no).
  static AccessoryCatalog? get cached => _cache;

  static const _prefsKey = 'accessory_catalog_v1';

  /// Carga el catálogo. Los accesorios viven en el servidor (tabla
  /// accessory_catalog, con las imágenes en el repositorio público) y quedan
  /// guardados en el teléfono: se usa lo guardado al instante y se actualiza
  /// en segundo plano. Las imágenes las baja [prefetchOwned]. El JSON del
  /// juego solo trae los lugares.
  static Future<AccessoryCatalog> load({AssetBundle? bundle}) async {
    if (_cache != null) return _cache!;
    final raw = jsonDecode(
      await (bundle ?? rootBundle).loadString(
        'assets/accesorios/accesorios.json',
      ),
    ) as Map<String, dynamic>;
    final slots = [
      for (final s in raw['lugares'] as List)
        AccessorySlot(s['id'] as String, s['nombre'] as String),
    ];
    var items = [
      for (final a in raw['accesorios'] as List)
        Accessory.fromJson(Map<String, dynamic>.from(a as Map)),
    ];
    if (bundle == null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getString(_prefsKey);
        if (saved != null) {
          items = _parse(jsonDecode(saved) as List);
          unawaited(_refresh(slots, prefs));
        } else {
          final fresh = await _fetch().timeout(const Duration(seconds: 4));
          if (fresh != null) {
            await prefs.setString(_prefsKey, jsonEncode(fresh));
            items = _parse(fresh);
          }
        }
      } catch (fallo, pila) {
        Errores.anotar(fallo, pila, 'accessory_catalog.load');
      }
    }
    return _cache = AccessoryCatalog(slots, items);
  }

  static List<Accessory> _parse(List rows) => [
    for (final r in rows)
      Accessory.fromJson(Map<String, dynamic>.from(r as Map)),
  ];

  static Future<List<dynamic>?> _fetch() async {
    final rows = await Supabase.instance.client
        .from('accessory_catalog')
        .select('id, nombre, lugar, imagen, ancho, alto, x, y, w, zona')
        .order('sort', ascending: true);
    return rows.isEmpty ? null : rows;
  }

  static Future<void> _refresh(
    List<AccessorySlot> slots,
    SharedPreferences prefs,
  ) async {
    try {
      final fresh = await _fetch();
      if (fresh == null) return;
      await prefs.setString(_prefsKey, jsonEncode(fresh));
      final items = _parse(fresh);
      _cache = AccessoryCatalog(slots, items);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'accessory_catalog.refresh');
    }
  }

  /// Descarga en segundo plano las imágenes de los accesorios libres y de
  /// los que el jugador ya ganó. Los bloqueados se muestran con candado y se
  /// bajan recién al ganarlos. Las que ya están guardadas no se vuelven a
  /// bajar.
  static Future<void> prefetchOwned(Set<String> owned) async {
    final catalog = await load();
    await _prefetch([
      for (final a in catalog.items)
        if (a.zone == 0 || owned.contains(a.id)) a,
    ]);
  }

  static Future<void> _prefetch(List<Accessory> items) async {
    final cache = DefaultCacheManager();
    for (final a in items) {
      if (!a.image.startsWith('http')) continue;
      try {
        final hit = await cache.getFileFromCache(a.image);
        if (hit == null) await cache.downloadFile(a.image);
      } catch (fallo, pila) {
        Errores.anotar(fallo, pila, 'accessory_catalog.prefetch');
      }
    }
  }
}
