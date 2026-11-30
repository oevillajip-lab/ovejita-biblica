import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../../core/resources/recursos.dart';

/// Pieza de un muñeco armado por partes (rig.json): posición en el lienzo,
/// tamaño y punto de giro (0 a 1 dentro de la pieza).
class RigPart {
  RigPart(Map<String, dynamic> j)
    : id = j['id'] as String,
      img = j['img'] as String,
      x = (j['x'] as num).toDouble(),
      y = (j['y'] as num).toDouble(),
      w = (j['w'] as num).toDouble(),
      h = (j['h'] as num).toDouble(),
      px = (j['px'] as num?)?.toDouble() ?? 0.5,
      py = (j['py'] as num?)?.toDouble() ?? 0.5,
      rot = ((j['rot'] as num?)?.toDouble() ?? 0) * 3.14159265 / 180;

  final String id, img;
  final double x, y, w, h, px, py, rot;
}

class Rig {
  Rig(this.width, this.height, this.parts);
  final double width, height;
  final List<RigPart> parts;
}

/// Cambios de una pieza en un cuadro de la animación.
class RigPose {
  const RigPose({
    this.img,
    this.rot = 0,
    this.dx = 0,
    this.dy = 0,
    this.hide = false,
  });

  /// Imagen distinta (por ejemplo otra cara).
  final String? img;

  /// Giro extra en radianes alrededor del punto de giro.
  final double rot;

  /// Corrimiento en unidades del lienzo.
  final double dx, dy;
  final bool hide;
}

/// Carga los muñecos de un juego (una vez).
class RigLibrary {
  RigLibrary._(this.folder, this.rigs);

  final String folder;
  final Map<String, Rig> rigs;

  static final Map<String, Future<RigLibrary>> _cache = {};
  static final Map<String, RigLibrary> _ready = {};

  /// Ya cargado (sin esperar).
  static RigLibrary? ready(String folder) => _ready[folder];

  static Future<RigLibrary> load(String folder) => _cache[folder] ??= () async {
    final raw = jsonDecode(
      await Recursos.instance.texto('$folder/rig.json'),
    ) as Map<String, dynamic>;
    final rigs = <String, Rig>{};
    raw.forEach((name, v) {
      final m = v as Map<String, dynamic>;
      final size = (m['size'] as List).cast<num>();
      rigs[name] = Rig(size[0].toDouble(), size[1].toDouble(), [
        for (final p in m['parts'] as List) RigPart(p as Map<String, dynamic>),
      ]);
    });
    return _ready[folder] = RigLibrary._(folder, rigs);
  }();
}

/// Dibuja un muñeco con su alto en pantalla y las poses del cuadro actual.
class RigPuppet extends StatelessWidget {
  const RigPuppet({
    super.key,
    required this.library,
    required this.rig,
    required this.height,
    this.poses = const {},
    this.flip = false,
  });

  final RigLibrary library;
  final String rig;
  final double height;
  final Map<String, RigPose> poses;
  final bool flip;

  @override
  Widget build(BuildContext context) {
    final r = library.rigs[rig]!;
    final s = height / r.height;
    final children = <Widget>[];
    for (final p in r.parts) {
      final pose = poses[p.id];
      if (pose?.hide == true) continue;
      children.add(
        Positioned(
          left: (p.x + (pose?.dx ?? 0)) * s,
          top: (p.y + (pose?.dy ?? 0)) * s,
          width: p.w * s,
          height: p.h * s,
          child: Transform.rotate(
            angle: p.rot + (pose?.rot ?? 0),
            alignment: Alignment(p.px * 2 - 1, p.py * 2 - 1),
            child: Image(
              image: Recursos.instance.imagen(
                '${library.folder}/${pose?.img ?? p.img}.png',
              ),
              fit: BoxFit.fill,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
      );
    }
    Widget out = SizedBox(
      width: r.width * s,
      height: height,
      child: Stack(clipBehavior: Clip.none, children: children),
    );
    if (flip) out = Transform.flip(flipX: true, child: out);
    return out;
  }
}
