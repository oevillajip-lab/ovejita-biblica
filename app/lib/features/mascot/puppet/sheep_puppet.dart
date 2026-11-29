import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/accessories/accessory_catalog.dart';
import '../../../core/ui/game_image.dart';

import '../../../core/mascot/mascot_mood.dart';
import 'mood_look.dart';
import 'puppet_rig.dart';

/// El personaje armado por capas y animado: respira, parpadea, mueve las
/// orejas, salta, levanta los brazos, saluda, mastica y habla, según el
/// estado de ánimo. Funciona con cualquier personaje que tenga su carpeta
/// con `character.json` y sus piezas (ovejita, ovejito...).
class SheepPuppet extends StatefulWidget {
  const SheepPuppet({
    super.key,
    required this.characterId,
    this.mood = MascotMood.idle,
    this.talking = false,
    this.width = 180,
    this.accessories = const {},
  });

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
    with TickerProviderStateMixin {
  late final AnimationController _breathe;
  late final AnimationController _bounce;
  Future<PuppetRig>? _rig;
  bool _precached = false;

  Timer? _blinkTimer;
  bool _blinking = false;

  Timer? _mouthTimer;
  int _mouthFrame = 0;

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
    _breathe = AnimationController(vsync: this);
    _bounce = AnimationController(vsync: this);
    _rig = _loadAll(widget.characterId);
    _applyMood();
    _scheduleBlink();
  }

  @override
  void didUpdateWidget(SheepPuppet old) {
    super.didUpdateWidget(old);
    if (old.characterId != widget.characterId) {
      _rig = _loadAll(widget.characterId);
      _precached = false;
    }
    if (old.mood != widget.mood || old.talking != widget.talking) _applyMood();
  }

  void _applyMood() {
    final look = _look;
    _breathe
      ..duration = Duration(milliseconds: (look.breatheSeconds * 1000).round())
      ..repeat();
    if (look.bounce > 0) {
      _bounce
        ..duration = Duration(milliseconds: (look.bounceSeconds * 1000).round())
        ..repeat();
    } else {
      _bounce
        ..stop()
        ..value = 0;
    }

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
    final wait = 2200 + math.Random().nextInt(2800);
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
    _breathe.dispose();
    _bounce.dispose();
    super.dispose();
  }

  void _precache(PuppetRig rig) {
    if (_precached) return;
    _precached = true;
    for (final asset in rig.allAssets) {
      if (!GameImage.isVector(asset)) precacheImage(AssetImage(asset), context);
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
              child: AnimatedBuilder(
                animation: Listenable.merge([_breathe, _bounce]),
                builder: (context, _) => _buildFrame(rig),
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

  /// Accesorios puestos que hay que dibujar en un lugar.
  List<Widget> _accessories(bool Function(Accessory a) where) {
    final catalog = AccessoryCatalog.cached;
    if (catalog == null || widget.accessories.isEmpty) return const [];
    return [
      for (final id in widget.accessories.values)
        if (catalog.byId(id) case final a? when where(a))
          Positioned.fromRect(
            rect: Rect.fromCenter(
              center: Offset(a.x, a.y),
              width: a.w,
              height: a.w * a.height / a.width,
            ),
            child: _img(a.image),
          ),
    ];
  }

  Widget _buildFrame(PuppetRig rig) {
    final look = _look;
    final breath = math.sin(_breathe.value * 2 * math.pi);
    final jump = look.bounce * math.sin(_bounce.value * math.pi).abs();
    final bodyLift = -jump + breath * 3;

    final lower = <Widget>[];
    final upper = <Widget>[];

    var behindAdded = false;
    for (final layer in rig.layers) {
      if (layer.onlyFor != null && layer.onlyFor != rig.characterId) continue;
      final isLowerLayer =
          layer.id == 'sombra' || layer.id.startsWith('pierna');
      if (!isLowerLayer && !behindAdded) {
        // Mochila y capa van detrás de brazos y cuerpo.
        upper.addAll(_accessories((a) => a.behind));
        behindAdded = true;
      }
      final isLower = layer.id == 'sombra' || layer.id.startsWith('pierna');
      Widget child;

      if (layer.id == 'lana-cabeza' && rig.headWoolReplacement != null) {
        final size = rig.faceSizes['mechon'] ?? layer.rect.size;
        final w = layer.rect.width;
        final rect = Rect.fromCenter(
          center: layer.rect.center.translate(0, -14),
          width: w,
          height: w * size.height / size.width,
        );
        upper.add(
          Positioned.fromRect(
            rect: rect,
            child: _img(rig.headWoolReplacement!),
          ),
        );
        continue;
      }

      child = _img(rig.piece(layer.id));

      if (layer.id == 'sombra') {
        // La sombra se achica cuando salta.
        final scale = 1 - (jump / 300).clamp(0.0, 0.4);
        child = Transform.scale(scale: scale, child: child);
      } else if (layer.id.startsWith('oreja')) {
        final left = layer.id.endsWith('izq');
        final angle =
            (left ? -1 : 1) * (look.earsDroop * 0.35) +
            breath * 0.04 * (left ? 1 : -1);
        child = Transform.rotate(
          angle: angle,
          alignment: left ? Alignment.centerRight : Alignment.centerLeft,
          child: child,
        );
      } else if (layer.id.startsWith('brazo')) {
        final left = layer.id.endsWith('izq');
        var angle = (left ? 1 : -1) * look.armsUp * 0.95 + breath * 0.03;
        if (look.wave && !left) {
          angle = -1.0 + math.sin(_breathe.value * 2 * math.pi * 4) * 0.3;
        }
        child = Transform.rotate(
          angle: angle,
          alignment: left ? Alignment.topRight : Alignment.topLeft,
          child: child,
        );
      }

      (isLower ? lower : upper).add(
        Positioned.fromRect(rect: layer.rect, child: child),
      );
      // La ropa y lo del cuello van sobre el cuerpo y DEBAJO de la cabeza,
      // así nunca tapan la cara.
      if (layer.id == 'cuerpo-lana') {
        upper.addAll(_accessories((a) => a.slot == 'cuerpo'));
        upper.addAll(_accessories((a) => a.slot == 'cuello'));
      }
    }

    // Cara.
    final eyes = _blinking && look.blinks ? 'cerrados' : look.eyes;
    upper.add(
      _facePart(
        rig,
        rig.face('ojos-$eyes'),
        rig.faceSizes['ojos-$eyes'],
        rig.eyes,
      ),
    );

    final browName = look.brows;
    if (rig.hasBrows &&
        browName != null &&
        rig.faceSizes.containsKey('cejas-$browName')) {
      upper.add(
        _facePart(
          rig,
          rig.face('cejas-$browName'),
          rig.faceSizes['cejas-$browName'],
          rig.brows!,
        ),
      );
    }

    final mouth = widget.talking
        ? _talkFrames[_mouthFrame % _talkFrames.length]
        : look.chewing
        ? _chewFrames[_mouthFrame % _chewFrames.length]
        : look.mouth;
    upper.add(
      _facePart(rig, rig.mouthAsset(mouth), rig.mouthSizes[mouth], rig.mouth),
    );

    // Gafas, sombreros y lo que lleva en la mano, encima de todo.
    upper.addAll(_accessories((a) => a.slot == 'ojos'));
    upper.addAll(_accessories((a) => a.slot == 'cabeza' || a.slot == 'mano'));

    // Símbolo flotante: sube y baja; el "Zzz" además se desvanece al subir.
    // El carnerito no lleva corazón: usa brillos en su lugar.
    final symbol = look.symbol == 'corazon' && widget.characterId == 'ovejito'
        ? 'brillos'
        : look.symbol;
    Widget? symbolWidget;
    if (symbol != null && rig.symbolSizes.containsKey(symbol)) {
      final t = _breathe.value;
      final float = symbol == 'zzz' ? -t * 40 : math.sin(t * 2 * math.pi) * 10;
      final opacity = symbol == 'zzz' ? (1 - t).clamp(0.2, 1.0) : 1.0;
      symbolWidget = Opacity(
        opacity: opacity,
        child: Transform.translate(
          offset: Offset(0, float - jump),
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
        ...lower,
        Positioned.fill(
          child: Transform.translate(
            offset: Offset(0, bodyLift),
            child: Stack(clipBehavior: Clip.none, children: upper),
          ),
        ),
        if (symbolWidget != null) Positioned.fill(child: symbolWidget),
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

  Widget _img(String asset) => GameImage(asset, fit: BoxFit.fill);
}
