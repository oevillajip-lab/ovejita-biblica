import 'dart:convert';

import 'package:flutter/services.dart';

/// Una parada del mapa: una historia de la Biblia.
class MapStop {
  const MapStop({
    required this.title,
    required this.bookId,
    required this.chapter,
    required this.x,
    required this.y,
  });

  final String title;

  /// Libro y capítulo para leer la historia (códigos de la Biblia de la app).
  final String bookId;
  final int chapter;

  /// Posición sobre la imagen de la zona, de 0 a 1.
  final double x;
  final double y;

  factory MapStop.fromJson(Map<String, dynamic> j) => MapStop(
    title: j['titulo'] as String,
    bookId: j['libro'] as String,
    chapter: (j['capitulo'] as num).toInt(),
    x: (j['x'] as num).toDouble(),
    y: (j['y'] as num).toDouble(),
  );
}

/// Una zona del mapa (Edén, Egipto...). Los textos son editables en
/// assets/mapa/mapa.json; la imagen no lleva textos.
class MapZone {
  const MapZone({
    required this.id,
    required this.name,
    required this.reference,
    required this.image,
    required this.width,
    required this.height,
    required this.stops,
    this.pin,
  });

  final String id;
  final String name;
  final String reference;

  /// null si la ilustración todavía no existe (zona "próximamente").
  final String? image;
  final double width;
  final double height;
  final List<MapStop> stops;

  /// Lugar de la zona en el mapa general.
  final MapPin? pin;

  bool get ready => image != null && stops.isNotEmpty;

  factory MapZone.fromJson(Map<String, dynamic> j) => MapZone(
    id: j['id'] as String,
    name: j['nombre'] as String,
    reference: j['referencia'] as String,
    image: j['imagen'] as String?,
    width: (j['ancho'] as num).toDouble(),
    height: (j['alto'] as num).toDouble(),
    stops: [
      for (final s in j['paradas'] as List)
        MapStop.fromJson(Map<String, dynamic>.from(s as Map)),
    ],
    pin: j['general'] == null
        ? null
        : MapPin.fromJson(Map<String, dynamic>.from(j['general'] as Map)),
  );
}

/// Pin de una zona en el mapa general: posición (0 a 1), nombre y de qué
/// lado va el cartel con el nombre.
class MapPin {
  const MapPin({
    required this.x,
    required this.y,
    required this.label,
    required this.side,
  });

  final double x;
  final double y;
  final String label;

  /// 'left', 'right', 'top' o 'bottom'.
  final String side;

  factory MapPin.fromJson(Map<String, dynamic> j) => MapPin(
    x: (j['x'] as num).toDouble(),
    y: (j['y'] as num).toDouble(),
    label: j['etiqueta'] as String,
    side: j['lado'] as String? ?? 'bottom',
  );
}

/// Rótulo geográfico del mapa general (texto real, editable).
class MapLabel {
  const MapLabel({
    required this.text,
    required this.x,
    required this.y,
    required this.water,
  });

  final String text;
  final double x;
  final double y;
  final bool water;

  factory MapLabel.fromJson(Map<String, dynamic> j) => MapLabel(
    text: j['texto'] as String,
    x: (j['x'] as num).toDouble(),
    y: (j['y'] as num).toDouble(),
    water: j['agua'] == true,
  );
}

/// Mapa general: la imagen sin textos y los rótulos que se dibujan encima.
class MapOverview {
  const MapOverview({
    required this.image,
    required this.width,
    required this.height,
    required this.labels,
  });

  final String image;
  final double width;
  final double height;
  final List<MapLabel> labels;

  factory MapOverview.fromJson(Map<String, dynamic> j) => MapOverview(
    image: j['imagen'] as String,
    width: (j['ancho'] as num).toDouble(),
    height: (j['alto'] as num).toDouble(),
    labels: [
      for (final l in j['rotulos'] as List)
        MapLabel.fromJson(Map<String, dynamic>.from(l as Map)),
    ],
  );
}

class AdventureMap {
  const AdventureMap(this.zones, {this.overview});

  final List<MapZone> zones;
  final MapOverview? overview;

  /// Zona en la que está el jugador según las paradas completadas.
  int currentZone(int done) {
    var n = 0;
    for (var i = 0; i < zones.length; i++) {
      n += zones[i].stops.length;
      if (done < n) return i;
    }
    return zones.length - 1;
  }

  int get totalStops => zones.fold(0, (n, z) => n + z.stops.length);

  /// Índice global de la primera parada de una zona.
  int firstStopIndex(int zoneIndex) {
    var n = 0;
    for (var i = 0; i < zoneIndex; i++) {
      n += zones[i].stops.length;
    }
    return n;
  }

  static AdventureMap? _cache;

  static Future<AdventureMap> load({AssetBundle? bundle}) async {
    if (_cache != null) return _cache!;
    final raw = jsonDecode(
      await (bundle ?? rootBundle).loadString('assets/mapa/mapa.json'),
    ) as Map<String, dynamic>;
    return _cache = AdventureMap(
      [
        for (final z in raw['zonas'] as List)
          MapZone.fromJson(Map<String, dynamic>.from(z as Map)),
      ],
      overview: raw['general'] == null
          ? null
          : MapOverview.fromJson(
              Map<String, dynamic>.from(raw['general'] as Map),
            ),
    );
  }
}
