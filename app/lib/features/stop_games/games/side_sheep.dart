import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'rig_puppet.dart';

const _dir = 'assets/juegos/lado';

enum SidePose { idle, run, jump }

/// Ovejita o carnerito de costado, en cuatro patas, animado por piezas:
/// las cuatro patas se mueven por turno, el cuerpo rebota, la cabeza
/// acompaña, la colita se mueve y parpadea solo.
class SideSheep extends StatefulWidget {
  const SideSheep({
    super.key,
    required this.characterId,
    required this.t,
    this.pose = SidePose.run,
    this.faceRight = true,
    this.happy = false,
  });

  final String characterId;

  /// Tiempo del juego en segundos (marca el paso).
  final double t;
  final SidePose pose;
  final bool faceRight;
  final bool happy;

  @override
  State<SideSheep> createState() => _SideSheepState();
}

class _SideSheepState extends State<SideSheep> {
  RigLibrary? _lib = RigLibrary.ready(_dir);

  @override
  void initState() {
    super.initState();
    if (_lib == null) {
      RigLibrary.load(_dir).then((l) {
        if (mounted) setState(() => _lib = l);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lib = _lib;
    if (lib == null) return const SizedBox.shrink();
    final rig = widget.characterId == 'ovejito' ? 'carnerito' : 'ovejita';
    final t = widget.t;
    final run = widget.pose == SidePose.run;
    final jump = widget.pose == SidePose.jump;
    final s = math.sin(t * 15);
    final swing = run ? s * 0.55 : 0.0;
    final bob = run
        ? -(math.sin(t * 30).abs()) * 22
        : (jump ? 0.0 : math.sin(t * 2) * 4);
    final blink = (t * 0.7) % 3.2 < 0.12;
    final head = widget.happy
        ? '$rig-cabeza-feliz'
        : (blink ? '$rig-cabeza-guino' : '$rig-cabeza');
    final poses = <String, RigPose>{
      // Patas en diagonal: delantera cercana con trasera lejana, y al revés.
      'pata-del': RigPose(rot: jump ? -0.7 : swing, dy: bob),
      'pata-tras-lejos': RigPose(rot: jump ? 0.6 : swing, dy: bob),
      'pata-del-lejos': RigPose(rot: jump ? -0.5 : -swing, dy: bob),
      'pata-tras': RigPose(rot: jump ? 0.8 : -swing, dy: bob),
      'cuerpo': RigPose(dy: bob, rot: run ? s * 0.03 : (jump ? -0.08 : 0)),
      'cola': RigPose(dy: bob, rot: math.sin(t * (run ? 20 : 5)) * 0.35),
      'cabeza': RigPose(
        img: head,
        dy: bob * 1.2,
        rot: run
            ? math.sin(t * 15 + 1) * 0.06
            : (jump ? -0.15 : math.sin(t * 1.5) * 0.04),
      ),
    };
    return FittedBox(
      fit: BoxFit.contain,
      child: RigPuppet(
        library: lib,
        rig: rig,
        height: 280,
        poses: poses,
        flip: !widget.faceRight,
      ),
    );
  }
}
