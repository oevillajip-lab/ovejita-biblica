import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../core/resources/recursos.dart';
import 'mood_look.dart';

/// Una pieza del cuerpo con su posición en el lienzo.
class RigLayer {
  const RigLayer({required this.id, required this.rect, this.onlyFor});

  final String id;
  final Rect rect;

  /// Si no es null, la pieza solo se dibuja en ese personaje (p. ej. las
  /// mejillas rosadas, solo en la ovejita).
  final String? onlyFor;
}

/// Posición y escala de un grupo de piezas de la cara.
class FaceSlot {
  const FaceSlot({
    required this.centerX,
    required this.centerY,
    required this.scale,
  });

  final double centerX;
  final double centerY;
  final double scale;

  static FaceSlot? fromJson(
    Map<String, dynamic>? json, {
    double defaultX = 450,
  }) {
    if (json == null) return null;
    return FaceSlot(
      centerX: (json['center_x'] as num?)?.toDouble() ?? defaultX,
      centerY: (json['center_y'] as num).toDouble(),
      scale: (json['scale'] as num).toDouble(),
    );
  }
}

/// Puntos de giro del esqueleto, en el lienzo: de dónde se dobla cada
/// parte. Vienen de `huesos` en `piezas/armado.json`.
class RigBones {
  const RigBones({
    required this.feet,
    required this.hips,
    required this.neck,
    required this.shoulderLeft,
    required this.shoulderRight,
    required this.earLeft,
    required this.earRight,
  });

  /// Apoyo en el piso: desde acá se aplasta y estira al saltar.
  final Offset feet;

  /// Cadera: el cuerpo respira y se inclina desde acá.
  final Offset hips;

  /// Cuello: la cabeza gira desde acá.
  final Offset neck;
  final Offset shoulderLeft;
  final Offset shoulderRight;

  /// Donde se pega cada oreja a la cabeza.
  final Offset earLeft;
  final Offset earRight;

  static RigBones fromJson(Map<String, dynamic> j, double offsetY) {
    Offset p(String k) {
      final v = (j[k] as List<dynamic>).cast<num>();
      return Offset(v[0].toDouble(), v[1].toDouble() + offsetY);
    }

    return RigBones(
      feet: p('pies'),
      hips: p('cadera'),
      neck: p('cuello'),
      shoulderLeft: p('hombro-izq'),
      shoulderRight: p('hombro-der'),
      earLeft: p('oreja-izq'),
      earRight: p('oreja-der'),
    );
  }
}

/// Un hueso del esqueleto: cómo se mueve y qué dibuja, de atrás hacia
/// adelante. En `dibujo`: id de pieza, `#hueso` (hijo), `@ojos`, `@cejas`,
/// `@boca` o `@acc:<lugar>` (accesorios puestos de ese lugar).
class RigBoneDef {
  const RigBoneDef(this.movement, this.draw);

  /// Tipo de movimiento: raiz, cuerpo, cabeza, brazo-izq, brazo-der,
  /// oreja-izq, oreja-der, sombra o quieto.
  final String movement;
  final List<String> draw;
}

/// Todo lo necesario para armar un personaje por capas: piezas del cuerpo,
/// carpetas de la cara y dónde va cada cosa. Se arma a partir de
/// `character.json`, `piezas/armado.json` y los `partes.json` de cada carpeta,
/// así que cambiar de personaje es cambiar de carpeta, no de código.
class PuppetRig {
  PuppetRig({
    required this.characterId,
    required this.canvas,
    required this.piecesFolder,
    required this.layers,
    required this.bones,
    required this.skeleton,
    required this.drawOrder,
    required this.faceFolder,
    required this.mouthsFolder,
    required this.symbolsFolder,
    required this.faceSizes,
    required this.mouthSizes,
    required this.symbolSizes,
    required this.eyes,
    required this.mouth,
    required this.symbol,
    this.symbolSwap = const {},
    this.covers = const {},
    this.brows,
    this.headWoolReplacement,
    this.format = 'png',
    this.backFolder,
    this.backLayers = const [],
    this.backSkeleton = const {},
    this.backDrawOrder = const [],
  });

  /// Vista de espaldas (bloque "espalda" de armado.json): su carpeta de
  /// piezas, las piezas con su lugar, el esqueleto y el orden de dibujo.
  /// Si no hay, el personaje no gira.
  final String? backFolder;
  final List<RigLayer> backLayers;
  final Map<String, RigBoneDef> backSkeleton;
  final List<String> backDrawOrder;

  bool get tieneEspalda =>
      backFolder != null && backLayers.isNotEmpty && backDrawOrder.isNotEmpty;

  String backPiece(String id) => '$backFolder/$id.$format';

  final String characterId;
  final Size canvas;
  final String piecesFolder;
  final List<RigLayer> layers;
  final RigBones bones;

  /// Huesos por nombre y orden general de dibujo (de `piezas/armado.json`).
  final Map<String, RigBoneDef> skeleton;
  final List<String> drawOrder;

  /// Símbolos que este personaje cambia por otros (por ejemplo, el
  /// carnerito usa brillos en lugar de corazón).
  final Map<String, String> symbolSwap;

  /// Lo que tapa cada lugar de accesorio cuando tiene algo puesto (`tapa`
  /// de armado.json): por ejemplo, con gafas no se dibujan ojos ni cejas.
  final Map<String, Set<String>> covers;
  final String faceFolder;
  final String mouthsFolder;
  final String symbolsFolder;
  final Map<String, Size> faceSizes;
  final Map<String, Size> mouthSizes;
  final Map<String, Size> symbolSizes;
  final FaceSlot eyes;
  final FaceSlot mouth;
  final FaceSlot symbol;
  final FaceSlot? brows;
  final String? headWoolReplacement;

  /// Formato de las piezas: 'png' o 'svg' (campo "format" del rig en
  /// character.json). Para pasar a vector se cambian los archivos y este campo.
  final String format;

  bool get hasBrows => brows != null;

  String piece(String id) => '$piecesFolder/$id.$format';
  String face(String name) => '$faceFolder/$name.$format';
  String mouthAsset(String name) => '$mouthsFolder/$name.$format';
  String symbolAsset(String name) => '$symbolsFolder/$name.$format';

  /// Todas las imágenes que puede usar, para cargarlas antes y evitar
  /// parpadeos al cambiar de expresión.
  Iterable<String> get allAssets sync* {
    for (final l in layers) {
      yield piece(l.id);
    }
    if (headWoolReplacement != null) yield headWoolReplacement!;
    if (tieneEspalda) {
      for (final l in backLayers) {
        yield backPiece(l.id);
      }
    }
    for (final n in faceSizes.keys) {
      yield face(n);
    }
    for (final n in mouthSizes.keys) {
      yield mouthAsset(n);
    }
    for (final n in symbolSizes.keys) {
      yield symbolAsset(n);
    }
  }

  static final _cache = <String, Future<PuppetRig>>{};

  /// Carga el personaje y la tabla de emociones (las dos del servidor).
  static Future<PuppetRig> load(String characterId, {AssetBundle? bundle}) =>
      _cache.putIfAbsent(characterId, () async {
        final results = await Future.wait([
          _load(characterId, bundle ?? rootBundle),
          MoodLook.load(),
        ]);
        return results.first as PuppetRig;
      });

  static Future<PuppetRig> _load(String characterId, AssetBundle bundle) async {
    Future<Map<String, dynamic>> json(String path) async =>
        jsonDecode(await Recursos.instance.texto(path, bundle: bundle))
            as Map<String, dynamic>;
    Future<Map<String, Size>> sizes(String folder) async {
      final data = await json('$folder/partes.json');
      return data.map((k, v) {
        final wh = (v as List<dynamic>).cast<num>();
        return MapEntry(k, Size(wh[0].toDouble(), wh[1].toDouble()));
      });
    }

    final character = await json(
      'assets/characters/$characterId/character.json',
    );
    final rig = character['rig'] as Map<String, dynamic>;
    final piecesFolder = character['pieces_folder'] as String;
    final armado = await json('$piecesFolder/armado.json');
    final offsetY = (rig['body_offset_y'] as num?)?.toDouble() ?? 0;
    final canvas = rig['canvas'] as Map<String, dynamic>;

    List<RigLayer> leerPiezas(Object? lista) => [
      for (final l
          in ((lista as List<dynamic>?) ?? const [])
              .cast<Map<String, dynamic>>())
        RigLayer(
          id: l['id'] as String,
          rect: Rect.fromLTWH(
            (l['x'] as num).toDouble(),
            (l['y'] as num).toDouble() + offsetY,
            (l['w'] as num).toDouble(),
            (l['h'] as num).toDouble(),
          ),
          onlyFor: l['solo'] as String?,
        ),
    ];
    Map<String, RigBoneDef> leerEsqueleto(Object? m) => {
      for (final e in ((m as Map<String, dynamic>?) ?? const {}).entries)
        e.key: RigBoneDef(
          (e.value as Map)['mov'] as String,
          ((e.value as Map)['dibujo'] as List).cast<String>(),
        ),
    };

    final layers = leerPiezas(armado['layers']);
    final espalda = armado['espalda'] as Map<String, dynamic>?;

    final faceFolder = rig['face_folder'] as String;
    final mouthsFolder = rig['mouths_folder'] as String;
    final symbolsFolder = rig['symbols_folder'] as String;

    return PuppetRig(
      characterId: characterId,
      canvas: Size(
        (canvas['w'] as num).toDouble(),
        (canvas['h'] as num).toDouble(),
      ),
      piecesFolder: piecesFolder,
      layers: layers,
      bones: RigBones.fromJson(
        armado['huesos'] as Map<String, dynamic>,
        offsetY,
      ),
      skeleton: leerEsqueleto(armado['esqueleto']),
      backFolder: espalda?['carpeta'] as String?,
      backLayers: leerPiezas(espalda?['layers']),
      backSkeleton: leerEsqueleto(espalda?['esqueleto']),
      backDrawOrder: [...?(espalda?['dibujo'] as List?)?.cast<String>()],
      drawOrder: (armado['dibujo'] as List).cast<String>(),
      covers: {
        ...?(armado['tapa'] as Map<String, dynamic>?)?.map(
          (k, v) => MapEntry(k, (v as List).cast<String>().toSet()),
        ),
      },
      symbolSwap: {
        ...?(rig['cambia_simbolos'] as Map<String, dynamic>?)?.map(
          (k, v) => MapEntry(k, v as String),
        ),
      },
      faceFolder: faceFolder,
      mouthsFolder: mouthsFolder,
      symbolsFolder: symbolsFolder,
      faceSizes: await sizes(faceFolder),
      mouthSizes: await sizes(mouthsFolder),
      symbolSizes: await sizes(symbolsFolder),
      eyes: FaceSlot.fromJson(rig['eyes'] as Map<String, dynamic>)!,
      mouth: FaceSlot.fromJson(rig['mouth'] as Map<String, dynamic>)!,
      symbol: FaceSlot.fromJson(rig['symbol'] as Map<String, dynamic>)!,
      brows: FaceSlot.fromJson(rig['brows'] as Map<String, dynamic>?),
      headWoolReplacement: rig['head_wool_replacement'] as String?,
      format: rig['format'] as String? ?? 'png',
    );
  }
}
