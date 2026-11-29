import 'dart:convert';

import 'package:flutter/services.dart';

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

  static Future<AccessoryCatalog> load({AssetBundle? bundle}) async {
    if (_cache != null) return _cache!;
    final raw = jsonDecode(
      await (bundle ?? rootBundle).loadString(
        'assets/accesorios/accesorios.json',
      ),
    ) as Map<String, dynamic>;
    return _cache = AccessoryCatalog(
      [
        for (final s in raw['lugares'] as List)
          AccessorySlot(s['id'] as String, s['nombre'] as String),
      ],
      [
        for (final a in raw['accesorios'] as List)
          Accessory.fromJson(Map<String, dynamic>.from(a as Map)),
      ],
    );
  }
}
