import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/accessories/accessory_catalog.dart';
import '../../../core/mascot/mascot_mood.dart';
import '../../../core/ui/game_image.dart';
import 'mood_look.dart';
import 'puppet_pose.dart';
import 'puppet_rig.dart';
import '../../../core/resources/recursos.dart';

/// El personaje armado con un esqueleto y animado: respira, mece la cabeza,
/// mueve las orejas, salta con estiramiento, levanta los brazos, saluda,
/// tiembla, mastica y habla, según el estado de ánimo. Cada accesorio va
/// enganchado a su hueso (sombrero y gafas a la cabeza, ropa al cuerpo, lo
/// de la mano al brazo), así que acompaña cada movimiento.
///
/// Funciona con cualquier personaje que tenga su carpeta con
/// `character.json` y sus piezas (ovejita, ovejito...).
class SheepPuppet extends StatefulWidget {
  const SheepPuppet({
    super.key,
    required this.characterId,
    this.mood = MascotMood.idle,
    this.talking = false,
    this.width = 180,
    this.accessories = const {},
    this.deEspaldas = false,
    this.soloCabeza = false,
  });

  /// Dibuja solo la cabeza (orejas, lana y cara con sus gestos), sin cuerpo
  /// ni brazos: por ejemplo, las cabecitas de la viborita.
  final bool soloCabeza;

  /// Se dibuja de espaldas (si el personaje tiene piezas de espaldas en su
  /// armado.json; si no, de frente).
  final bool deEspaldas;

  /// Accesorios puestos: { lugar: id }.
  final Map<String, String> accessories;

  final String characterId;
  final MascotMood mood;

  /// Mueve la boca como si hablara (mientras suena una voz o aparece un texto).
  final bool talking;

  /// Ancho en pantalla. El alto se calcula según el lienzo del personaje.
  final double width;

  @override
  State<SheepPuppet> createState() => _SheepPuppetState();
}

class _SheepPuppetState extends State<SheepPuppet>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _frame = ValueNotifier<int>(0);
  Future<PuppetRig>? _rig;
  bool _precached = false;

  /// Movimiento actual: se acerca de a poco al de la emoción elegida.
  PuppetPose _pose = const PuppetPose();
  Duration _last = Duration.zero;

  // Fases de cada ritmo (en vueltas). Se acumulan para que al cambiar la
  // velocidad no haya saltos.
  double _breathPhase = 0;
  double _bouncePhase = 0;
  double _swayPhase = 0;
  double _time = 0;

  // Movimiento suelto de una oreja: cuándo empezó y cuál.
  final _rnd = math.Random();
  double _nextFlick = 3;
  double _flickStart = -10;
  bool _flickLeft = true;

  Timer? _blinkTimer;
  bool _blinking = false;

  Timer? _mouthTimer;
  int _mouthFrame = 0;

  // Balanceo de lo que va en la mano: un péndulo que se queda atrás cuando
  // el brazo se mueve y vuelve a colgar derecho.
  double _manoAng = 0;
  double _manoVel = 0;
  double _brazoAntes = 0;
  double _brazoVel = 0;
  double _tAntes = 0;

  static const _talkFrames = [
    'abierta-chica',
    'o',
    'abierta-grande',
    'sonrisa',
    'abierta-chica',
    'abierta-grande',
  ];
  static const _chewFrames = ['masticando', 'abierta-chica'];

  MoodLook get _look => MoodLook.of(widget.mood);

  @override
  void initState() {
    super.initState();
    _pose = _look.pose;
    _ticker = createTicker(_tick)..start();
    _rig = _loadAll(widget.characterId);
    _applyMouth();
    _scheduleBlink();
  }

  @override
  void didUpdateWidget(SheepPuppet old) {
    super.didUpdateWidget(old);
    if (old.characterId != widget.characterId) {
      _rig = _loadAll(widget.characterId);
      _precached = false;
    }
    if (old.mood != widget.mood || old.talking != widget.talking) {
      _applyMouth();
    }
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = elapsed;
    _time += dt;
    // Pasa de una emoción a otra en un cuarto de segundo, sin saltos.
    _pose = PuppetPose.lerp(_pose, _look.pose, 1 - math.exp(-dt / 0.25));
    _breathPhase += _pose.breathHz * dt;
    _bouncePhase += _pose.bounceHz * dt;
    _swayPhase += _pose.swayHz * dt;
    if (_time >= _nextFlick) {
      _flickStart = _time;
      _flickLeft = _rnd.nextBool();
      _nextFlick = _time + 3.5 + _rnd.nextDouble() * 4.5;
    }
    _frame.value++;
  }

  void _applyMouth() {
    final look = _look;
    _mouthTimer?.cancel();
    _mouthFrame = 0;
    if (widget.talking || look.chewing) {
      _mouthTimer = Timer.periodic(
        Duration(milliseconds: widget.talking ? 130 : 260),
        (_) {
          if (mounted) setState(() => _mouthFrame++);
        },
      );
    }
  }

  void _scheduleBlink() {
    _blinkTimer?.cancel();
    final wait = 2200 + _rnd.nextInt(2800);
    _blinkTimer = Timer(Duration(milliseconds: wait), () {
      if (!mounted) return;
      setState(() => _blinking = true);
      // Se guarda en el mismo campo para cancelarlo si la pantalla se cierra.
      _blinkTimer = Timer(const Duration(milliseconds: 140), () {
        if (!mounted) return;
        setState(() => _blinking = false);
        _scheduleBlink();
      });
    });
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _mouthTimer?.cancel();
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _precache(PuppetRig rig) {
    if (_precached) return;
    _precached = true;
    for (final asset in rig.allAssets) {
      if (!GameImage.isVector(asset)) {
        precacheImage(Recursos.instance.imagen(asset), context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PuppetRig>(
      future: _rig,
      builder: (context, snapshot) {
        final rig = snapshot.data;
        final height =
            widget.width *
            (rig?.canvas.height ?? 1260) /
            (rig?.canvas.width ?? 900);
        if (rig == null) return SizedBox(width: widget.width, height: height);
        _precache(rig);
        return SizedBox(
          width: widget.width,
          height: height,
          child: FittedBox(
            child: SizedBox.fromSize(
              size: rig.canvas,
              child: ValueListenableBuilder<int>(
                valueListenable: _frame,
                builder: (context, _, _) => _buildFrame(rig),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Carga el personaje y, de paso, el catálogo de accesorios.
  static Future<PuppetRig> _loadAll(String id) async {
    final results = await Future.wait([
      PuppetRig.load(id),
      AccessoryCatalog.load(),
    ]);
    return results.first as PuppetRig;
  }

  /// Accesorios puestos de una sección, en coordenadas del lienzo. Lo de la
  /// mano gira desde su agarre con el balanceo; de espaldas se ve su imagen
  /// de espaldas, espejado u oculto, según la sección.
  List<Widget> _accessories(String slot, PuppetRig rig, double brazo) {
    final catalog = AccessoryCatalog.cached;
    if (catalog == null || widget.accessories.isEmpty) return const [];
    final espaldas = widget.deEspaldas && rig.tieneEspalda;
    final out = <Widget>[];
    for (final id in widget.accessories.values) {
      final a = catalog.byId(id);
      if (a == null || a.slot != slot) continue;
      final sec = catalog.seccionDe(a);
      if (!sec.modo.vestido || sec.modo == ModoSeccion.reemplaza) continue;
      var img = a.image;
      var espejo = false;
      var x = a.x;
      if (espaldas) {
        switch (sec.espalda) {
          case VistaEspalda.oculto:
            continue;
          case VistaEspalda.propia:
            final e = a.espalda;
            if (e == null) continue;
            img = e;
          case VistaEspalda.espejo:
            espejo = true;
            x = rig.canvas.width - a.x;
        }
      }
      final h = a.w * a.height / a.width;
      if (sec.modo == ModoSeccion.mano) {
        final ag = a.agarre ?? sec.agarre;
        final fx = ag?[0] ?? 0.5;
        final fy = ag?[1] ?? 0.5;
        final b = (a.balanceo ?? sec.balanceo).clamp(0.0, 1.0);
        // Cuelga: se queda derecho aunque gire el brazo, y se mece.
        final giro = b * (_manoAng - brazo);
        out.add(
          Positioned(
            left: x - a.w * (espejo ? 1 - fx : fx),
            top: a.y - h * fy,
            width: a.w,
            height: h,
            child: Transform.rotate(
              angle: espejo ? -giro : giro,
              alignment: Alignment((espejo ? 1 - fx : fx) * 2 - 1, fy * 2 - 1),
              child: _img(img, espejo: espejo),
            ),
          ),
        );
        continue;
      }
      out.add(
        Positioned.fromRect(
          rect: Rect.fromCenter(center: Offset(x, a.y), width: a.w, height: h),
          child: _img(img, espejo: espejo),
        ),
      );
    }
    return out;
  }

  /// Piezas del cuerpo reemplazadas por lo puesto (túnicas, mangas, gorros
  /// grandes): pieza -> (imagen, cuánto se agranda, espejada).
  Map<String, (String, List<double>, bool)> _reemplazos(bool espaldas) {
    final catalog = AccessoryCatalog.cached;
    if (catalog == null || widget.accessories.isEmpty) return const {};
    final out = <String, (String, List<double>, bool)>{};
    for (final id in widget.accessories.values) {
      final a = catalog.byId(id);
      if (a == null) continue;
      final sec = catalog.seccionDe(a);
      if (sec.modo != ModoSeccion.reemplaza) continue;
      final pieza = sec.pieza;
      if (pieza != null) {
        final atras = espaldas ? a.espalda : null;
        out[pieza] = (
          atras ?? a.image,
          a.caja ?? sec.caja,
          espaldas && atras == null,
        );
      }
      for (final e in a.piezas(deEspaldas: espaldas).entries) {
        out[e.key] = (e.value, const [0, 0, 0, 0], false);
      }
    }
    return out;
  }

  /// Integra el balanceo de la mano con el movimiento del brazo.
  void _balancear(double brazo) {
    final dt = (_time - _tAntes).clamp(0.0, 0.05);
    _tAntes = _time;
    if (dt <= 0) return;
    final vel = (brazo - _brazoAntes) / dt;
    final acc = ((vel - _brazoVel) / dt).clamp(-400.0, 400.0);
    _brazoAntes = brazo;
    _brazoVel = vel;
    // Péndulo: vuelve a colgar derecho (ángulo 0) y el brazo que acelera lo
    // empuja hacia atrás.
    final fuerza = -40 * math.sin(_manoAng) - 4 * _manoVel - 1.4 * acc;
    _manoVel += fuerza * dt;
    _manoAng = (_manoAng + _manoVel * dt).clamp(-1.2, 1.2);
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

  /// Un hueso: sus piezas se mueven juntas con la transformación dada.
  static Widget _bone(Matrix4 m, List<Widget> children) => Positioned.fill(
    child: Transform(
      transform: m,
      child: Stack(clipBehavior: Clip.none, children: children),
    ),
  );

  Widget _buildFrame(PuppetRig rig) {
    final look = _look;
    final p = _pose;
    final b = rig.bones;
    const tau = 2 * math.pi;

    final breath = math.sin(_breathPhase * tau);
    final sway = math.sin(_swayPhase * tau);
    final swayVel = math.cos(_swayPhase * tau);

    // Salto: sube y baja; se estira en el aire y se aplasta al tocar el piso.
    final hop = _bouncePhase % 1;
    final lift = p.bounce * math.sin(math.pi * hop);
    final hopVel = math.cos(math.pi * hop); // + subiendo, − bajando
    final hopStrength = (p.bounce / 55).clamp(0.0, 1.0);
    final contact = math.min(hop, 1 - hop);
    final squash =
        hopStrength *
        (0.05 * hopVel.abs() - 0.11 * math.exp(-math.pow(contact / 0.06, 2)));
    final rootScaleY = 1 + squash;
    final rootScaleX = 1 - squash * 0.6;
    final trembleX = p.tremble * math.sin(_time * tau * 14);

    // Cuerpo: respira desde la cadera y se encoge si tiene miedo o pena.
    final crouch = 1 - 0.05 * p.crouch;
    final bodyM = _around(
      b.hips,
      angle: p.bodyLean + sway * p.headSway * 0.25,
      scaleX: (1 - p.breathDepth * 0.5 * breath) * (1 + 0.02 * p.crouch),
      scaleY: (1 + p.breathDepth * breath) * crouch,
    );

    // Cabeza: inclinada, meciéndose, acompaña la respiración con un poco de
    // retraso y, si hace falta, niega.
    final shake = p.headShake * math.sin(_time * tau * 2.2);
    final headM = _around(
      b.neck,
      angle: p.headTilt + p.headSway * sway + shake,
      move: Offset(
        0,
        p.headDrop + 3 * math.sin(_breathPhase * tau - 0.7) - lift * 0.04,
      ),
    );

    // Orejas: caen o se paran según el ánimo, rebotan con el salto, se
    // atrasan un poco cuando la cabeza se mece y de vez en cuando se mueven
    // solas.
    double earAngle(bool left) {
      final side = left ? -1.0 : 1.0;
      final flickT = (_time - _flickStart) / 0.32;
      final flick = (flickT >= 0 && flickT <= 1 && left == _flickLeft)
          ? p.earFlicks * 0.22 * math.sin(math.pi * flickT)
          : 0.0;
      return side * (p.earsDroop * 0.38) +
          side * 0.2 * hopStrength * hopVel +
          side * 0.025 * breath -
          0.6 * p.headSway * swayVel -
          side * flick;
    }

    // Brazos: levantados o pegados al cuerpo, se balancean con el salto.
    // El derecho saluda o lleva la mano al mentón.
    double armAngle(bool left) {
      final side = left ? 1.0 : -1.0;
      final base =
          p.armsUp * 0.95 + 0.035 * breath - 0.18 * hopStrength * hopVel;
      var angle = side * base;
      if (!left) {
        angle -= p.armRightUp * 1.1;
        final waving = -1.0 + math.sin(_time * tau * 1.6) * 0.3;
        angle = angle + (waving - angle) * p.wave;
      }
      return angle;
    }

    Matrix4 armM(bool left) =>
        _around(left ? b.shoulderLeft : b.shoulderRight, angle: armAngle(left));

    Matrix4 earM(bool left) =>
        _around(left ? b.earLeft : b.earRight, angle: earAngle(left));

    final brazoDer = armAngle(false);
    _balancear(brazoDer);
    final espaldas = widget.deEspaldas && rig.tieneEspalda;
    final reemplazos = _reemplazos(espaldas);

    final rootM = _around(
      b.feet,
      scaleX: rootScaleX,
      scaleY: rootScaleY,
      move: Offset(trembleX, -lift),
    );

    // Piezas de este personaje (las que dicen "solo" para otro no van).
    final layers = {
      for (final l in espaldas ? rig.backLayers : rig.layers)
        if (l.onlyFor == null || l.onlyFor == rig.characterId) l.id: l,
    };

    // La sombra se queda en el piso y se achica cuando salta.
    final shadowScale = 1 - (lift / 300).clamp(0.0, 0.4);
    final shadowCenter = layers['sombra']?.rect.center ?? b.feet;

    Matrix4 movement(String type) => switch (type) {
      'raiz' => rootM,
      'cuerpo' => bodyM,
      'cabeza' => headM,
      'brazo-izq' => armM(true),
      'brazo-der' => armM(false),
      'oreja-izq' => earM(true),
      'oreja-der' => earM(false),
      'sombra' => _around(
        shadowCenter,
        scaleX: shadowScale,
        scaleY: shadowScale,
      ),
      _ => Matrix4.identity(),
    };

    Widget? piece(String id) {
      final layer = layers[id];
      if (layer == null) return null;
      // Una pieza reemplazada por lo puesto (túnica, mangas, gorro grande).
      if (reemplazos[id] case (final img, final c, final espejo)) {
        final rc = layer.rect;
        return Positioned.fromRect(
          rect: Rect.fromLTRB(
            rc.left + c[0],
            rc.top + c[1],
            rc.right + c[2],
            rc.bottom + c[3],
          ),
          child: _img(img, espejo: espejo),
        );
      }
      // El carnerito cambia la lana de la cabeza por su mechón.
      if (!espaldas && id == 'lana-cabeza' && rig.headWoolReplacement != null) {
        final size = rig.faceSizes['mechon'] ?? layer.rect.size;
        final w = layer.rect.width;
        return Positioned.fromRect(
          rect: Rect.fromCenter(
            center: layer.rect.center.translate(0, -14),
            width: w,
            height: w * size.height / size.width,
          ),
          child: _img(rig.headWoolReplacement!),
        );
      }
      return Positioned.fromRect(
        rect: layer.rect,
        child: _img(espaldas ? rig.backPiece(layer.id) : rig.piece(layer.id)),
      );
    }

    // Cara.
    final eyes = _blinking && look.blinks ? 'cerrados' : look.eyes;
    final browName = look.brows;
    final mouth = widget.talking
        ? _talkFrames[_mouthFrame % _talkFrames.length]
        : look.chewing
        ? _chewFrames[_mouthFrame % _chewFrames.length]
        : look.mouth;

    // Lo tapado por un accesorio puesto (por ejemplo, ojos bajo las gafas)
    // no se dibuja.
    final catalog = AccessoryCatalog.cached;
    final puestos = [
      for (final id in widget.accessories.values) ?catalog?.byId(id),
    ];
    final worn = {for (final a in puestos) '@acc:${a.slot}'};
    final covered = {
      for (final e in rig.covers.entries)
        if (worn.contains(e.key)) ...e.value,
      // Lo que tapa cada sección (secciones.json, "tapa"); de espaldas la
      // cara no se ve igual.
      if (!espaldas)
        for (final a in puestos) ...?catalog?.seccionDe(a).tapa,
    };

    Iterable<Widget> special(String what) sync* {
      if (covered.contains(what)) return;
      if (what == '@ojos') {
        yield _facePart(
          rig,
          rig.face('ojos-$eyes'),
          rig.faceSizes['ojos-$eyes'],
          rig.eyes,
        );
      } else if (what == '@cejas') {
        if (rig.hasBrows &&
            browName != null &&
            rig.faceSizes.containsKey('cejas-$browName')) {
          yield _facePart(
            rig,
            rig.face('cejas-$browName'),
            rig.faceSizes['cejas-$browName'],
            rig.brows!,
          );
        }
      } else if (what == '@boca') {
        yield _facePart(
          rig,
          rig.mouthAsset(mouth),
          rig.mouthSizes[mouth],
          rig.mouth,
        );
      } else if (what.startsWith('@acc:')) {
        yield* _accessories(what.substring(5), rig, brazoDer);
      }
    }

    // Arma los huesos según el esqueleto del archivo de armado: cada uno
    // dibuja sus cosas en el orden indicado. Hueso y lista se llaman entre
    // sí, por eso el hueso se declara antes.
    late final Widget? Function(String name, Set<String> open) bone;
    List<Widget> draw(List<String> items, Set<String> open) => [
      for (final item in items)
        if (item.startsWith('#'))
          ?bone(item.substring(1), open)
        else if (item.startsWith('@'))
          ...special(item)
        else if (!covered.contains(item))
          ?piece(item),
    ];

    bone = (name, open) {
      final def = (espaldas ? rig.backSkeleton : rig.skeleton)[name];
      // Un hueso que no existe, o que se contiene a sí mismo, no se dibuja.
      if (def == null || open.contains(name)) return null;
      return _bone(movement(def.movement), draw(def.draw, {...open, name}));
    };

    // Símbolo flotante: acompaña a la cabeza; el "Zzz" sube y se desvanece.
    // Cada personaje puede cambiar un símbolo por otro (character.json).
    final symbol = rig.symbolSwap[look.symbol] ?? look.symbol;
    Widget? symbolWidget;
    if (symbol != null && rig.symbolSizes.containsKey(symbol)) {
      final t = (_time * 0.3) % 1;
      final float = symbol == 'zzz'
          ? -t * 60
          : math.sin(_time * tau * 0.5) * 10;
      final opacity = symbol == 'zzz' ? (1 - t).clamp(0.0, 1.0) : 1.0;
      symbolWidget = Opacity(
        opacity: opacity,
        child: Transform.translate(
          offset: Offset(trembleX, float - lift + p.headDrop * 0.5),
          child: Stack(
            children: [
              _facePart(
                rig,
                rig.symbolAsset(symbol),
                rig.symbolSizes[symbol],
                rig.symbol,
              ),
            ],
          ),
        ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (widget.soloCabeza)
          ?bone('cabeza', const {})
        else
          ...draw(espaldas ? rig.backDrawOrder : rig.drawOrder, const {}),
        if (symbolWidget != null && !espaldas)
          Positioned.fill(child: symbolWidget),
      ],
    );
  }

  Widget _facePart(PuppetRig rig, String asset, Size? natural, FaceSlot slot) {
    final size = natural ?? const Size(100, 100);
    final rect = Rect.fromCenter(
      center: Offset(slot.centerX, slot.centerY),
      width: size.width * slot.scale,
      height: size.height * slot.scale,
    );
    return Positioned.fromRect(rect: rect, child: _img(asset));
  }

  Widget _img(String asset, {bool espejo = false}) {
    final img = GameImage(asset, fit: BoxFit.fill);
    return espejo ? Transform.flip(flipX: true, child: img) : img;
  }
}
