import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../errores/errores.dart';
import '../resources/recursos.dart';

part 'partes/secciones.dart';

/// Un accesorio del armario (túnica, gorro, gafas, estante, tesoro...).
///
/// Todo viene del servidor: la tabla accessory_catalog (que arma la tarea
/// Contenido desde contenido/accesorios/) y, en `datos`, lo propio de cada
/// uno: su texto, la imagen suelta para el armario, la de espaldas, las
/// piezas que reemplaza, el agarre de lo que va en la mano o la grilla de
/// un estante. Ver docs/accesorios.md.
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
    this.datos = const {},
  });

  /// Zona del mapa que lo regala al completarse (0 = libre desde el inicio;
  /// más que las zonas del mapa = solo en la tienda o en eventos).
  final int zone;

  final String id;
  final String name;

  /// Sección (lugar) del personaje: el id de una de las secciones de
  /// secciones.json (cabeza, ojos, cuerpo, mano, estante, tesoro...).
  final String slot;

  /// Imagen puesta (de frente). En una túnica, el cuerpo vestido.
  final String image;

  /// Tamaño natural de la imagen (para la proporción).
  final double width;
  final double height;

  /// Centro y ancho sobre el lienzo del personaje (900 × 1220). En lo que va
  /// en la mano con agarre, (x, y) es el punto de agarre.
  final double x;
  final double y;
  final double w;

  /// Lo propio de este accesorio (ver la ayuda de la clase).
  final Map<String, dynamic> datos;

  String? _texto(String k) => switch (datos[k]) {
    final String s when s.isNotEmpty => s,
    _ => null,
  };

  /// Explicación que se ve al tocarlo (con su referencia bíblica).
  String get texto => _texto('texto') ?? '';

  /// Cómo se consigue, para cuando alguien lo ve puesto en otra ovejita y
  /// quiere saber («se gana completando Jueces»). Es contenido: se escribe en
  /// accesorios.json, sin compilar.
  String get como => _texto('como') ?? '';

  /// Imagen suelta para el armario, la tienda y el álbum (sin el molde del
  /// personaje). Si no hay, la puesta.
  String get icono => _texto('sola') ?? image;

  /// Imagen de espaldas (para cuando el personaje gira).
  String? get espalda => _texto('espalda');

  /// Piezas extra que reemplaza, por id de pieza (mangas de un camperón).
  Map<String, String> piezas({bool deEspaldas = false}) => {
    ...?switch (datos[deEspaldas ? 'piezas_espalda' : 'piezas']) {
      final Map m => {
        for (final e in m.entries)
          if (e.value is String) '${e.key}': e.value as String,
      },
      _ => null,
    },
  };

  /// Caja propia sobre la pieza que reemplaza: [izq, arriba, der, abajo]
  /// (lo que se agranda la pieza, en puntos del lienzo).
  List<double>? get caja => _numeros(datos['caja'], 4);

  /// Punto de agarre (0 a 1 sobre la imagen) de lo que va en la mano.
  List<double>? get agarre => _numeros(datos['agarre'], 2);

  /// Cuánto se balancea al moverse (0 = rígido, 1 = cuelga suelto).
  double? get balanceo => (datos['balanceo'] as num?)?.toDouble();

  /// Precio en talentos (si se vende en la tienda).
  int? get precio => (datos['precio'] as num?)?.toInt();

  /// Nivel desde el que se puede comprar (1 si no se indica).
  int get nivel => (datos['nivel'] as num?)?.toInt() ?? 1;

  /// Grilla de lugares de un estante: columnas × filas dentro de la caja
  /// [x0, y0, x1, y1] (0 a 1 sobre la imagen).
  EstanteLugares? get lugares => switch (datos['lugares']) {
    final Map m => EstanteLugares.desdeJson(Map<String, dynamic>.from(m)),
    _ => null,
  };

  static List<double>? _numeros(Object? v, int n) {
    if (v is! List || v.length != n || v.any((e) => e is! num)) return null;
    return [for (final e in v) (e as num).toDouble()];
  }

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
    datos: switch (j['datos']) {
      final Map m => Map<String, dynamic>.from(m),
      _ => const {},
    },
  );
}

/// Dónde van los tesoros dentro de un estante.
class EstanteLugares {
  const EstanteLugares({
    required this.columnas,
    required this.filas,
    required this.x0,
    required this.y0,
    required this.x1,
    required this.y1,
  });

  final int columnas;
  final int filas;
  final double x0;
  final double y0;
  final double x1;
  final double y1;

  int get total => columnas * filas;

  /// Caja del lugar [i] (0 a 1 sobre la imagen del estante).
  ({double x, double y, double w, double h}) lugar(int i) {
    final cw = (x1 - x0) / columnas;
    final ch = (y1 - y0) / filas;
    return (
      x: x0 + cw * (i % columnas),
      y: y0 + ch * (i ~/ columnas),
      w: cw,
      h: ch,
    );
  }

  factory EstanteLugares.desdeJson(Map<String, dynamic> j) => EstanteLugares(
    columnas: (j['columnas'] as num?)?.toInt() ?? 1,
    filas: (j['filas'] as num?)?.toInt() ?? 1,
    x0: (j['x0'] as num?)?.toDouble() ?? 0,
    y0: (j['y0'] as num?)?.toDouble() ?? 0,
    x1: (j['x1'] as num?)?.toDouble() ?? 1,
    y1: (j['y1'] as num?)?.toDouble() ?? 1,
  );
}

/// Catálogo de accesorios y secciones. Las secciones vienen de
/// assets/accesorios/secciones.json (del servidor, con las del juego de
/// respaldo) y los accesorios de la tabla accessory_catalog.
class AccessoryCatalog {
  AccessoryCatalog(this.slots, this.items, [this.grupos = const []]);

  final List<AccessorySlot> slots;
  final List<Accessory> items;
  final List<GrupoSecciones> grupos;

  GrupoSecciones? grupo(String id) {
    for (final g in grupos) {
      if (g.id == id) return g;
    }
    return null;
  }

  List<PestanaArmario>? _pestanas;

  /// Las pestañas del armario, en el orden de las secciones. Las secciones
  /// de un mismo grupo caen en una sola pestaña, donde aparece la primera.
  /// Se arman una vez: el catálogo no cambia, se reemplaza.
  List<PestanaArmario> get pestanas => _pestanas ??= _armarPestanas();

  List<PestanaArmario> _armarPestanas() {
    final orden = <String>[];
    final miembros = <String, List<String>>{};
    for (final s in slots) {
      if (!s.visible) continue;
      final id = s.grupo ?? s.id;
      if (!miembros.containsKey(id)) orden.add(id);
      (miembros[id] ??= <String>[]).add(s.id);
    }
    final lista = <PestanaArmario>[];
    for (final id in orden) {
      final dentro = miembros[id]!;
      final g = grupo(id);
      // Una pestaña de una sola sección toma el nombre y el texto de ella.
      final sola = dentro.length == 1 ? seccion(dentro.first) : null;
      lista.add(
        PestanaArmario(
          id: id,
          name: g?.name ?? sola?.name ?? id,
          texto: g?.texto ?? sola?.texto ?? '',
          secciones: dentro,
        ),
      );
    }
    return lista;
  }

  Accessory? byId(String id) {
    for (final a in items) {
      if (a.id == id) return a;
    }
    return null;
  }

  AccessorySlot? seccion(String id) {
    for (final s in slots) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// La sección de un accesorio (o una «encima» si no está en la lista).
  AccessorySlot seccionDe(Accessory a) =>
      seccion(a.slot) ?? AccessorySlot(a.slot, a.slot);

  /// Las secciones de un modo (por ejemplo, la del estante).
  Iterable<AccessorySlot> deModo(ModoSeccion m) =>
      slots.where((s) => s.modo == m);

  static AccessoryCatalog? _cache;

  /// Ya cargado (o null si todavía no).
  static AccessoryCatalog? get cached => _cache;

  /// Para pruebas: usa este catálogo.
  @visibleForTesting
  static void usar(AccessoryCatalog c) => _cache = c;

  /// Avisa cuando el catálogo se actualiza del servidor.
  static final cambios = StreamController<void>.broadcast();

  static const _prefsKey = 'accessory_catalog_v2';
  static const _secciones = 'assets/accesorios/secciones.json';

  /// Carga el catálogo: lo guardado en el teléfono al instante y se
  /// actualiza en segundo plano. Las imágenes las baja [prefetchOwned].
  static Future<AccessoryCatalog> load({AssetBundle? bundle}) async {
    if (_cache != null) return _cache!;
    final (slots: slots, grupos: grupos) = await _cargarSecciones(
      bundle ?? rootBundle,
    );
    var items = <Accessory>[];
    if (bundle == null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getString(_prefsKey);
        if (saved != null) {
          items = _parse(jsonDecode(saved) as List);
          unawaited(_refresh(slots, prefs));
        } else {
          final fresh = await _fetch().timeout(const Duration(seconds: 6));
          if (fresh != null) {
            await prefs.setString(_prefsKey, jsonEncode(fresh));
            items = _parse(fresh);
          }
        }
      } catch (fallo, pila) {
        Errores.anotar(fallo, pila, 'accessory_catalog.load');
      }
    }
    return _cache = AccessoryCatalog(slots, items, grupos);
  }

  /// Secciones y grupos del servidor; si todavía no llegaron, los del juego.
  static Future<({List<AccessorySlot> slots, List<GrupoSecciones> grupos})>
  _cargarSecciones(AssetBundle bundle) async {
    try {
      final j = jsonDecode(await Recursos.instance.texto(_secciones));
      final lista = j is Map ? j['secciones'] : null;
      if (lista is List && lista.isNotEmpty) {
        return (
          slots: [
            for (final s in lista)
              if (s is Map && s['id'] is String)
                AccessorySlot.desdeJson(Map<String, dynamic>.from(s)),
          ],
          grupos: _grupos(j is Map ? j['grupos'] : null),
        );
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'accessory_catalog.secciones');
    }
    final raw = jsonDecode(
      await bundle.loadString('assets/accesorios/accesorios.json'),
    ) as Map<String, dynamic>;
    return (
      slots: [
        for (final s in raw['lugares'] as List)
          AccessorySlot.desdeJson(Map<String, dynamic>.from(s as Map)),
      ],
      grupos: _grupos(raw['grupos']),
    );
  }

  static List<GrupoSecciones> _grupos(Object? lista) => [
    if (lista is List)
      for (final g in lista)
        if (g is Map && g['id'] is String)
          GrupoSecciones.desdeJson(Map<String, dynamic>.from(g)),
  ];

  static List<Accessory> _parse(List rows) => [
    for (final r in rows)
      Accessory.fromJson(Map<String, dynamic>.from(r as Map)),
  ];

  static Future<List<dynamic>?> _fetch() async {
    final rows = await Supabase.instance.client
        .from('accessory_catalog')
        .select('id, nombre, lugar, imagen, ancho, alto, x, y, w, zona, datos')
        .eq('enabled', true)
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
      final secciones = await _cargarSecciones(rootBundle);
      _cache = AccessoryCatalog(
        secciones.slots,
        _parse(fresh),
        secciones.grupos,
      );
      cambios.add(null);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'accessory_catalog.refresh');
    }
  }

  /// Vuelve a pedir el catálogo (al volver al armario o al ganar algo).
  static Future<void> actualizar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await _refresh(_cache?.slots ?? const [], prefs);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'accessory_catalog.actualizar');
    }
  }

  /// Todas las imágenes de un accesorio (puesta, suelta, espalda, piezas).
  static Iterable<String> imagenes(Accessory a) => {
    a.image,
    a.icono,
    ?a.espalda,
    ...a.piezas().values,
    ...a.piezas(deEspaldas: true).values,
  };

  /// Descarga en segundo plano las imágenes de lo que el jugador tiene y,
  /// después, las sueltas de todo lo demás (para que en el armario y en el
  /// estante se vea qué existe aunque todavía no se haya ganado). Las que
  /// ya están guardadas no se vuelven a bajar.
  static Future<void> prefetchOwned(Set<String> owned) async {
    final catalog = await load();
    await _prefetch([
      for (final a in catalog.items)
        if (a.zone == 0 || owned.contains(a.id)) ...imagenes(a),
    ]);
    await _prefetch([
      for (final a in catalog.items)
        if (!(a.zone == 0 || owned.contains(a.id))) a.icono,
    ]);
  }

  static Future<void> _prefetch(List<String> urls) async {
    final cache = DefaultCacheManager();
    for (final u in urls) {
      if (!u.startsWith('http')) continue;
      try {
        final hit = await cache.getFileFromCache(u);
        if (hit == null) await cache.downloadFile(u);
      } catch (fallo, pila) {
        Errores.anotar(fallo, pila, 'accessory_catalog.prefetch');
      }
    }
  }
}
