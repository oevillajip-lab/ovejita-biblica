import 'dart:convert';

import '../../../core/mascot/mascot_mood.dart';
import '../../../core/resources/recursos.dart';
import 'puppet_pose.dart';

/// Cómo se ve y se mueve el personaje en cada estado de ánimo. Todo viene de
/// `assets/characters/emociones.json` (carpeta contenido/recursos): ojos,
/// boca, cejas, símbolo y movimiento se cambian sin compilar.
class MoodLook {
  const MoodLook({
    required this.eyes,
    required this.mouth,
    this.brows = 'normal',
    this.symbol,
    this.pose = const PuppetPose(),
    this.blinks = true,
    this.chewing = false,
  });

  /// Ojos: el archivo es `ojos-<nombre>.png`.
  final String eyes;

  /// Archivo de boca.
  final String mouth;

  /// Cejas: archivo `cejas-<nombre>.png` (solo personajes con cejas).
  /// `null` = sin cejas aparte, porque esos ojos ya traen las cejas dibujadas.
  final String? brows;

  /// Símbolo flotante sobre la cabeza.
  final String? symbol;

  /// Movimiento del esqueleto.
  final PuppetPose pose;

  final bool blinks;
  final bool chewing;

  static const _file = 'assets/characters/emociones.json';

  /// Mientras se lee el archivo (una fracción de segundo la primera vez), el
  /// personaje está tranquilo.
  static const _calm = MoodLook(eyes: 'abiertos', mouth: 'sonrisa');

  static Map<String, MoodLook> _table = const {};
  static Future<void>? _loading;

  /// Lee las emociones (una vez).
  static Future<void> load() => _loading ??= () async {
    final raw = jsonDecode(
      await Recursos.instance.texto(_file),
    ) as Map<String, dynamic>;
    _table = {
      for (final e in raw.entries)
        if (!e.key.startsWith('_'))
          e.key: _parse(Map<String, dynamic>.from(e.value as Map)),
    };
  }();

  static MoodLook of(MascotMood mood) => _table[mood.name] ?? _calm;

  static MoodLook _parse(Map<String, dynamic> j) {
    final m = Map<String, dynamic>.from(j['movimiento'] as Map? ?? const {});
    double v(String k, double normal) => (m[k] as num?)?.toDouble() ?? normal;
    const n = PuppetPose();
    return MoodLook(
      eyes: j['ojos'] as String,
      mouth: j['boca'] as String,
      brows: j.containsKey('cejas') ? j['cejas'] as String? : 'normal',
      symbol: j['simbolo'] as String?,
      blinks: j['parpadea'] as bool? ?? true,
      chewing: j['mastica'] as bool? ?? false,
      pose: PuppetPose(
        breathHz: v('respiraciones', n.breathHz),
        breathDepth: v('inflado', n.breathDepth),
        bounce: v('salto', n.bounce),
        bounceHz: v('saltos_por_segundo', n.bounceHz),
        headTilt: v('cabeza_inclinada', n.headTilt),
        headDrop: v('cabeza_baja', n.headDrop),
        headSway: v('vaiven', n.headSway),
        swayHz: v('vaiven_hz', n.swayHz),
        headShake: v('niega', n.headShake),
        bodyLean: v('cuerpo_inclinado', n.bodyLean),
        crouch: v('encogida', n.crouch),
        tremble: v('temblor', n.tremble),
        earsDroop: v('orejas_caidas', n.earsDroop),
        armsUp: v('brazos_arriba', n.armsUp),
        armRightUp: v('brazo_derecho_arriba', n.armRightUp),
        wave: v('saluda', n.wave),
        earFlicks: v('mueve_orejas', n.earFlicks),
      ),
    );
  }
}
