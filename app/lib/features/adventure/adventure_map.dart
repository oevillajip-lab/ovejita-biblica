import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../../core/resources/recursos.dart';
import 'camino_zona.dart';
import 'estrellas_parada.dart';

export 'estrellas_parada.dart';

/// Una parada del mapa: una historia de la Biblia.
class MapStop {
  const MapStop({
    required this.title,
    required this.bookId,
    required this.chapter,
    required this.x,
    required this.y,
    this.summary = '',
    this.kidsGame = const {},
  });

  final String title;

  /// Una frase que cuenta lo que pasa (se muestra antes del juego).
  final String summary;

  /// Juego para niños: { tipo: elegir | atrapar | carrera, ... }.
  final Map<String, dynamic> kidsGame;

  /// Libro y capítulo para leer la historia (códigos de la Biblia de la app).
  final String bookId;
  final int chapter;

  /// Posición sobre la imagen de la zona, de 0 a 1.
  ///
  /// En las zonas por capas no viene en los datos: la pone [enCamino] a
  /// partir del camino de la zona.
  final double x;
  final double y;

  /// La misma parada, movida a [x] e [y].
  MapStop enCamino(double x, double y) => MapStop(
    title: title,
    bookId: bookId,
    chapter: chapter,
    x: x,
    y: y,
    summary: summary,
    kidsGame: kidsGame,
  );

  /// Una parada sin `x` ni `y` queda en el centro hasta que el camino de la
  /// zona la acomode.
  factory MapStop.fromJson(Map<String, dynamic> j) => MapStop(
    title: j['titulo'] as String,
    bookId: j['libro'] as String,
    chapter: (j['capitulo'] as num).toInt(),
    x: j['x'] is num ? (j['x'] as num).toDouble() : 0.5,
    y: j['y'] is num ? (j['y'] as num).toDouble() : 0.5,
    summary: j['resumen'] as String? ?? '',
    kidsGame: Map<String, dynamic>.from((j['ninos'] as Map?) ?? const {}),
  );
}

/// Pregunta de una zona (para jóvenes y adultos).
class ZoneQuestion {
  const ZoneQuestion(this.question, this.options, this.correct, this.reference);

  final String question;
  final List<String> options;
  final int correct;
  final String reference;

  factory ZoneQuestion.fromJson(Map<String, dynamic> j) => ZoneQuestion(
    j['pregunta'] as String,
    (j['opciones'] as List).cast<String>(),
    (j['correcta'] as num).toInt(),
    j['cita'] as String? ?? '',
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
    this.questions = const [],
    this.pairs = const [],
    this.fondo,
    this.camino,
    this.iconos = const [],
    this.tamanoParada = 0.15,
    this.estrellasParada = const EstrellasParada(),
  });

  /// Preguntas de la zona (jóvenes y adultos).
  final List<ZoneQuestion> questions;

  /// Pares para "unir con flecha": (izquierda, derecha).
  final List<(String, String)> pairs;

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

  /// Fondo liso de la zona, para los mundos armados por capas.
  final String? fondo;

  /// El camino por donde van las paradas (null: las paradas traen su lugar).
  final CaminoZona? camino;

  /// Los dibujos que se ponen encima del fondo.
  final List<MapIcono> iconos;

  /// Diámetro del circulito de cada parada, como parte del ancho del mapa.
  ///
  /// Un mundo con muchas paradas los necesita más chicos para que no se
  /// amontonen. Sale de `paradas_tamano` en mapa.json.
  final double tamanoParada;

  /// Estrellas debajo de las paradas hechas (de mapa.json).
  final EstrellasParada estrellasParada;

  /// Armada por capas: fondo + camino + dibujos, en vez de una sola imagen.
  bool get porCapas => fondo != null;

  /// Los dibujos en el orden en que se pintan: primero el `orden` que diga
  /// el servidor y, a igual orden, los de más arriba del mapa van detrás.
  List<MapIcono> get iconosEnOrden => iconos.toList()
    ..sort(
      (a, b) =>
          a.orden != b.orden ? a.orden.compareTo(b.orden) : a.y.compareTo(b.y),
    );

  /// La imagen de abajo de todo, sea la pintada o el fondo liso.
  String? get imagenFondo => image ?? fondo;

  bool get ready => imagenFondo != null && stops.isNotEmpty;

  factory MapZone.fromJson(
    Map<String, dynamic> j, {
    EstrellasParada estrellas = const EstrellasParada(),
  }) {
    final camino = CaminoZona.leer(j['camino']);
    var paradas = [
      for (final s in j['paradas'] as List)
        MapStop.fromJson(Map<String, dynamic>.from(s as Map)),
    ];
    // Con camino, las paradas se reparten solas: la primera al principio, la
    // última al final. Así agregar una parada desde el servidor no obliga a
    // tocar la imagen ni a calcular coordenadas a mano.
    if (camino != null) {
      final lugares = camino.repartir(paradas.length);
      paradas = [
        for (var i = 0; i < paradas.length; i++)
          paradas[i].enCamino(lugares[i].$1, lugares[i].$2),
      ];
    }
    return MapZone._desde(
      j,
      paradas,
      camino,
      EstrellasParada.leer(j['estrellas_paradas'], estrellas),
    );
  }

  factory MapZone._desde(
    Map<String, dynamic> j,
    List<MapStop> paradas,
    CaminoZona? camino,
    EstrellasParada estrellas,
  ) => MapZone(
    estrellasParada: estrellas,
    id: j['id'] as String,
    name: j['nombre'] as String,
    reference: j['referencia'] as String,
    image: j['imagen'] as String?,
    width: (j['ancho'] as num).toDouble(),
    height: (j['alto'] as num).toDouble(),
    stops: paradas,
    fondo: j['fondo'] as String?,
    camino: camino,
    iconos: MapIcono.lista(j['iconos']),
    tamanoParada: j['paradas_tamano'] is num
        ? (j['paradas_tamano'] as num).toDouble().clamp(0.04, 0.25)
        : 0.15,
    questions: [
      for (final q in (j['preguntas'] as List?) ?? const [])
        ZoneQuestion.fromJson(Map<String, dynamic>.from(q as Map)),
    ],
    pairs: [
      for (final p in (j['parejas'] as List?) ?? const [])
        ((p as Map)['a'] as String, p['b'] as String),
    ],
    pin: j['general'] == null
        ? null
        : MapPin.fromJson(Map<String, dynamic>.from(j['general'] as Map)),
  );
}

/// Pin de una zona en el mapa general: posición (0 a 1), nombre y de qué
/// lado va el cartel con el nombre.
/// Puntos de paso [[x, y], ...] del camino que llega a un lugar (para que la
/// línea del viaje rodee el mar o siga la costa). Lo que no se entiende se
/// descarta.
List<(double, double)> leerCamino(Object? v) => [
  for (final p in (v is List ? v : const []))
    if (p is List && p.length == 2 && p[0] is num && p[1] is num)
      ((p[0] as num).toDouble(), (p[1] as num).toDouble()),
];

class MapPin {
  const MapPin({
    required this.x,
    required this.y,
    required this.label,
    required this.side,
    this.map = 'general',
    this.camino = const [],
  });

  /// Puntos de paso del camino que llega aquí.
  final List<(double, double)> camino;

  /// En qué mapa está el pin ('general' o 'canaan').
  final String map;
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
    map: j['mapa'] as String? ?? 'general',
    camino: leerCamino(j['camino']),
  );
}

/// Región del mapa general que abre un mapa ampliado (por ejemplo, Canaán).
class MapRegion {
  const MapRegion({
    required this.id,
    required this.label,
    required this.x,
    required this.y,
    required this.side,
    required this.opens,
    required this.zoneIds,
    this.camino = const [],
  });

  /// Puntos de paso del camino que llega aquí.
  final List<(double, double)> camino;

  final String id;
  final String label;
  final double x;
  final double y;
  final String side;

  /// Mapa que se abre al tocarla.
  final String opens;

  /// Zonas que hay dentro.
  final List<String> zoneIds;

  factory MapRegion.fromJson(Map<String, dynamic> j) => MapRegion(
    id: j['id'] as String,
    label: j['etiqueta'] as String,
    x: (j['x'] as num).toDouble(),
    y: (j['y'] as num).toDouble(),
    side: j['lado'] as String? ?? 'bottom',
    opens: j['abre'] as String,
    zoneIds: (j['zonas'] as List).cast<String>(),
    camino: leerCamino(j['camino']),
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
/// Un lugar de la Biblia marcado en el mapa (no es una zona del viaje): se
/// ve su nombre siempre y, cuando se completa la zona que lo cuenta, al
/// tocarlo dice qué pasó ahí. Viene de mapa.json ("lugares").
class MapLugar {
  const MapLugar({
    required this.nombre,
    required this.x,
    required this.y,
    this.zona,
    this.texto = '',
    this.cita = '',
  });

  final String nombre;

  /// Punto exacto del lugar: el puntito se dibuja justo ahí y el nombre a
  /// su derecha. En mapa.json va en `punto_x`/`punto_y`; `x`/`y` quedan
  /// corridos para las versiones viejas que centraban puntito y nombre.
  final double x;
  final double y;

  /// Id de la zona que hay que completar para descubrirlo (null: abierto).
  final String? zona;
  final String texto;
  final String cita;

  factory MapLugar.fromJson(Map<String, dynamic> j) => MapLugar(
    nombre: (j['nombre'] as String?) ?? '',
    x: ((j['punto_x'] ?? j['x']) as num).toDouble(),
    y: ((j['punto_y'] ?? j['y']) as num).toDouble(),
    zona: j['zona'] as String?,
    texto: (j['texto'] as String?) ?? '',
    cita: (j['cita'] as String?) ?? '',
  );
}

/// Dibujo decorativo sobre el mapa (pirámides, arca, palmeras…). Todo en
/// fracciones del mapa, así se agrega o se mueve desde mapa.json.
class MapIcono {
  const MapIcono({
    required this.imagen,
    required this.x,
    required this.y,
    required this.ancho,
    required this.alto,
    this.ancla = 0.75,
    this.orden = 0,
    this.voltear = false,
  });

  final String imagen;

  /// Punto del mapa (0..1) donde se apoya el dibujo.
  final double x;
  final double y;

  /// Tamaño en fracción del ancho y del alto del mapa.
  final double ancho;
  final double alto;

  /// Qué parte del dibujo (0 arriba, 1 abajo) cae sobre el punto.
  final double ancla;

  /// Más alto se pinta después. A igual orden mandan los de más abajo del
  /// mapa, que son los que están más cerca.
  final int orden;

  /// Espejado, para que el mismo árbol no se vea repetido.
  final bool voltear;

  /// Lee la lista de dibujos de una zona. Lo que no se entiende se
  /// descarta: un dibujo mal escrito en el servidor no rompe el mapa.
  static List<MapIcono> lista(Object? v) => [
    for (final i in (v is List ? v : const []))
      if (i is Map) ?MapIcono.fromJson(Map<String, dynamic>.from(i)),
  ];

  static MapIcono? fromJson(Map<String, dynamic> j) {
    final img = j['imagen'];
    final x = j['x'], y = j['y'], an = j['ancho'], al = j['alto'];
    if (img is! String || x is! num || y is! num || an is! num || al is! num) {
      return null;
    }
    return MapIcono(
      imagen: img,
      x: x.toDouble(),
      y: y.toDouble(),
      ancho: an.toDouble(),
      alto: al.toDouble(),
      ancla: (j['ancla'] as num?)?.toDouble() ?? 0.75,
      orden: (j['orden'] as num?)?.toInt() ?? 0,
      voltear: j['voltear'] == true,
    );
  }
}

class MapOverview {
  const MapOverview({
    required this.image,
    required this.width,
    required this.height,
    required this.labels,
    this.regions = const [],
    this.zoom = 1.4,
    this.lugares = const [],
    this.iconos = const [],
    this.zoomMax = 2.0,
  });

  /// Dibujos decorativos encima del mapa.
  final List<MapIcono> iconos;

  /// Acercamiento máximo (desde mapa.json, campo "zoom_max").
  final double zoomMax;

  /// Lugares de la Biblia marcados en el mapa.
  final List<MapLugar> lugares;

  final String image;
  final double width;
  final double height;
  final List<MapLabel> labels;
  final List<MapRegion> regions;

  /// Acercamiento con que abre el mapa (desde mapa.json, campo "zoom").
  final double zoom;

  factory MapOverview.fromJson(Map<String, dynamic> j) => MapOverview(
    image: j['imagen'] as String,
    width: (j['ancho'] as num).toDouble(),
    height: (j['alto'] as num).toDouble(),
    labels: [
      for (final l in j['rotulos'] as List)
        MapLabel.fromJson(Map<String, dynamic>.from(l as Map)),
    ],
    regions: [
      for (final r in (j['regiones'] as List?) ?? const [])
        MapRegion.fromJson(Map<String, dynamic>.from(r as Map)),
    ],
    zoom: (j['zoom'] as num?)?.toDouble() ?? 1.4,
    lugares: [
      for (final l in (j['lugares'] as List?) ?? const [])
        if (l is Map && l['x'] is num && l['y'] is num)
          MapLugar.fromJson(Map<String, dynamic>.from(l)),
    ],
    iconos: [
      for (final i in (j['iconos'] as List?) ?? const [])
        if (i is Map) ?MapIcono.fromJson(Map<String, dynamic>.from(i)),
    ],
    zoomMax: ((j['zoom_max'] as num?)?.toDouble() ?? 2.0).clamp(1.0, 4.0),
  );
}

class AdventureMap {
  const AdventureMap(this.zones, {this.maps = const {}});

  final List<MapZone> zones;

  /// Mapas de la vista general: 'general' y los ampliados (por ejemplo 'canaan').
  final Map<String, MapOverview> maps;

  int zoneIndex(String id) => zones.indexWhere((z) => z.id == id);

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

  /// Huella de mapa.json con la que se armó [_cache]: si el servidor sube
  /// otro mapa, la próxima vez que se abra se lee de nuevo.
  static String? _cacheHuella;
  static const _archivo = 'assets/mapa/mapa.json';

  /// El mapa ya leído (null si todavía no se cargó).
  static AdventureMap? get cached => _cache;

  /// Precarga el mapa y sus dibujos para que Aventura abra al instante.
  static Future<void> warmUp(BuildContext context) async {
    final map = await load();
    if (!context.mounted) return;
    for (final v in map.maps.values) {
      unawaited(precacheImage(Recursos.instance.imagen(v.image), context));
      for (final i in v.iconos) {
        if (i.imagen.startsWith('http')) continue;
        unawaited(precacheImage(Recursos.instance.imagen(i.imagen), context));
      }
    }
  }

  static Future<AdventureMap> load({AssetBundle? bundle}) async {
    final huella = Recursos.instance.huella(_archivo);
    if (_cache != null && huella == _cacheHuella) return _cache!;
    final raw = jsonDecode(
      await Recursos.instance.texto(_archivo, bundle: bundle),
    ) as Map<String, dynamic>;
    _cacheHuella = huella;
    final estrellas = EstrellasParada.leer(raw['estrellas_paradas']);
    return _cache = AdventureMap(
      [
        for (final z in raw['zonas'] as List)
          MapZone.fromJson(
            Map<String, dynamic>.from(z as Map),
            estrellas: estrellas,
          ),
      ],
      maps: {
        for (final e in ((raw['mapas'] as Map?) ?? const {}).entries)
          e.key as String: MapOverview.fromJson(
            Map<String, dynamic>.from(e.value as Map),
          ),
      },
    );
  }
}
