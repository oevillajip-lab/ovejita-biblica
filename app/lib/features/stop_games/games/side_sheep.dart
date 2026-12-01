import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'rig_puppet.dart';
import '../../../core/resources/recursos.dart';
import '../../../core/sound/sonidos.dart';

const _dir = 'assets/juegos/lado';

enum SidePose { idle, run, jump }

/// Ovejita o carnerito de costado, en cuatro patas, con un esqueleto: el
/// cuerpo lleva la cabeza, la colita y las patas, así todo se mueve junto.
/// Al correr las patas van en diagonal y se doblan al adelantarse, el cuerpo
/// se aplasta al pisar y la cabeza acompaña con un poco de retraso; quieta,
/// respira y mira; al saltar encoge las patas y se estira.
///
/// En los juegos va sin accesorios: se lucen en el modo de dos patas.
class SideSheep extends StatefulWidget {
  const SideSheep({
    super.key,
    required this.characterId,
    required this.t,
    this.pose = SidePose.run,
    this.faceRight = true,
    this.happy = false,
    this.conSonido = true,
  });

  final String characterId;

  /// Tiempo del juego en segundos (marca el paso).
  final double t;
  final SidePose pose;
  final bool faceRight;
  final bool happy;

  /// Suenan sus patitas y sus saltos (la ovejita del jugador).
  final bool conSonido;

  @override
  State<SideSheep> createState() => _SideSheepState();
}

class _SideSheepState extends State<SideSheep> {
  RigLibrary? _lib = RigLibrary.ready(_dir);

  /// Trancos por segundo al correr (el mismo paso del dibujo).
  static const _trancos = 2.4;

  /// Sonidos de la ovejita: las patitas en cada tranco mientras corre y el
  /// salto al despegar del suelo.
  @override
  void didUpdateWidget(SideSheep old) {
    super.didUpdateWidget(old);
    if (!widget.conSonido) return;
    final ahora = widget.pose, antes = old.pose;
    if (ahora == SidePose.run &&
        antes == SidePose.run &&
        (widget.t * _trancos).floor() != (old.t * _trancos).floor()) {
      unawaited(Sonidos.instance.tocar('pasos'));
    } else if (ahora == SidePose.jump && antes != SidePose.jump) {
      unawaited(Sonidos.instance.tocar('salto'));
    }
  }

  @override
  void initState() {
    super.initState();
    if (_lib == null) {
      RigLibrary.load(_dir).then((l) {
        if (mounted) setState(() => _lib = l);
      });
    }
  }

  /// Gira y escala alrededor de un punto, y después desplaza.
  static Matrix4 _around(
    Offset pivot, {
    double angle = 0,
    double scaleX = 1,
    double scaleY = 1,
    Offset move = Offset.zero,
  }) => Matrix4.identity()
    ..translateByDouble(pivot.dx + move.dx, pivot.dy + move.dy, 0, 1)
    ..rotateZ(angle)
    ..scaleByDouble(scaleX, scaleY, 1, 1)
    ..translateByDouble(-pivot.dx, -pivot.dy, 0, 1);

  static Widget _bone(Matrix4 m, List<Widget> children) => Positioned.fill(
    child: Transform(
      transform: m,
      child: Stack(clipBehavior: Clip.none, children: children),
    ),
  );

  /// Punto de giro de una pieza (donde se engancha), en el lienzo.
  static Offset _pivot(RigPart p) => Offset(p.x + p.w * p.px, p.y + p.h * p.py);

  @override
  Widget build(BuildContext context) {
    final lib = _lib;
    if (lib == null) return const SizedBox.shrink();
    final name = widget.characterId == 'ovejito' ? 'carnerito' : 'ovejita';
    final rig = lib.rigs[name]!;
    final parts = {for (final p in rig.parts) p.id: p};
    final t = widget.t;
    final run = widget.pose == SidePose.run;
    final jump = widget.pose == SidePose.jump;
    const tau = 2 * math.pi;

    // Paso: 2,4 trancos por segundo.
    final stride = t * _trancos * tau;
    // Dos pisadas por tranco: el cuerpo sube y baja dos veces.
    final footfall = math.sin(stride * 2).abs();
    final bob = run ? -footfall * 20 : 0.0;
    // Al pisar se aplasta un poco; en el aire se estira.
    final squash = run
        ? 0.035 * (footfall - 0.5) * 2
        : (jump ? 0.05 : 0.012 * math.sin(t * 0.42 * tau));
    final breath = math.sin(t * 0.42 * tau);

    final cuerpo = parts['cuerpo']!;
    final ground = Offset(cuerpo.x + cuerpo.w / 2, 690);
    final rootM = _around(
      ground,
      scaleX: 1 - squash * 0.6,
      scaleY: 1 + squash,
      move: Offset(0, bob),
    );

    // Cuerpo: se mece al correr, se inclina hacia arriba al saltar y respira
    // cuando está quieta.
    final bodyM = _around(
      _pivot(cuerpo),
      angle: run ? math.sin(stride + 0.6) * 0.035 : (jump ? -0.09 : 0),
      scaleY: run || jump ? 1 : 1 + 0.012 * breath,
    );

    // Cabeza: acompaña el paso con retraso; quieta mira alrededor; feliz la
    // levanta.
    final headAngle = run
        ? math.sin(stride * 2 - 1.1) * 0.05
        : jump
        ? -0.16
        : math.sin(t * 0.23 * tau) * 0.05 + math.sin(t * 0.61 * tau) * 0.015;
    final headM = _around(
      _pivot(parts['cabeza']!),
      angle: headAngle - (widget.happy ? 0.08 : 0),
      move: Offset(0, run ? footfall * 6 : 2 * breath),
    );

    // Colita: rápida al correr o feliz, lenta quieta.
    final tailM = _around(
      _pivot(parts['cola']!),
      angle: math.sin(t * (run || widget.happy ? 18 : 4.5)) * 0.35,
    );

    // Patas en diagonal: delantera cercana con trasera lejana, y al revés.
    // La que va hacia adelante se dobla (se acorta) para no arrastrar.
    Matrix4 legM(String id, double phase, double tuck) {
      final p = parts[id]!;
      if (jump) return _around(_pivot(p), angle: tuck, scaleY: 0.9);
      if (!run) return Matrix4.identity();
      final s = math.sin(stride + phase);
      final forward = math.max(0.0, math.cos(stride + phase));
      return _around(_pivot(p), angle: s * 0.55, scaleY: 1 - 0.12 * forward);
    }

    final blink = (t * 0.7) % 3.2 < 0.12;
    final headImg = widget.happy
        ? '$name-cabeza-feliz'
        : (blink ? '$name-cabeza-guino' : '$name-cabeza');

    Widget img(RigPart p, [String? other]) => Positioned(
      left: p.x,
      top: p.y,
      width: p.w,
      height: p.h,
      child: Image(
        image: Recursos.instance.imagen('$_dir/${other ?? p.img}.png'),
        fit: BoxFit.fill,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
      ),
    );

    final sheep = SizedBox(
      width: rig.width,
      height: rig.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _bone(rootM, [
            _bone(legM('pata-tras-lejos', 0, 0.6), [
              img(parts['pata-tras-lejos']!),
            ]),
            _bone(legM('pata-del-lejos', math.pi, -0.5), [
              img(parts['pata-del-lejos']!),
            ]),
            _bone(bodyM, [
              _bone(headM, [img(parts['cabeza']!, headImg)]),
              img(cuerpo),
              _bone(tailM, [img(parts['cola']!)]),
            ]),
            _bone(legM('pata-tras', math.pi, 0.8), [img(parts['pata-tras']!)]),
            _bone(legM('pata-del', 0, -0.7), [img(parts['pata-del']!)]),
          ]),
        ],
      ),
    );

    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: rig.width * 280 / rig.height,
        height: 280,
        child: FittedBox(
          child: widget.faceRight
              ? sheep
              : Transform.flip(flipX: true, child: sheep),
        ),
      ),
    );
  }
}
