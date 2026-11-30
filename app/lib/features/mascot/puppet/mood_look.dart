import '../../../core/mascot/mascot_mood.dart';
import 'puppet_pose.dart';

/// Cómo se ve y se mueve el personaje en cada estado de ánimo.
/// Los nombres de ojos, bocas, cejas y símbolos son los archivos PNG de las
/// carpetas `cara/`, `comun/bocas/` y `comun/simbolos/`.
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

  static MoodLook of(MascotMood mood) => switch (mood) {
    // Tranquila: respira, mece apenas la cabeza y mueve una oreja de vez en
    // cuando.
    MascotMood.idle => const MoodLook(eyes: 'abiertos', mouth: 'sonrisa'),
    MascotMood.happy => const MoodLook(
      eyes: 'felices',
      mouth: 'abierta-grande',
      symbol: 'corazon',
      blinks: false,
      pose: PuppetPose(
        bounce: 22,
        bounceHz: 1.1,
        headTilt: 0.08,
        headSway: 0.06,
        swayHz: 0.55,
        armsUp: 0.15,
        earsDroop: -0.1,
      ),
    ),
    MascotMood.celebrating => const MoodLook(
      eyes: 'felices',
      mouth: 'abierta-grande',
      symbol: 'brillos',
      blinks: false,
      pose: PuppetPose(
        bounce: 55,
        bounceHz: 1.45,
        headSway: 0.07,
        swayHz: 0.7,
        armsUp: 1,
        earsDroop: -0.2,
        earFlicks: 0,
      ),
    ),
    MascotMood.sad => const MoodLook(
      eyes: 'tristes',
      mouth: 'triste',
      brows: null,
      blinks: false,
      pose: PuppetPose(
        breathHz: 0.27,
        breathDepth: 0.018,
        headDrop: 22,
        headTilt: -0.07,
        headSway: 0.02,
        swayHz: 0.13,
        crouch: 0.4,
        earsDroop: 1,
        armsUp: -0.08,
        earFlicks: 0,
      ),
    ),
    MascotMood.hungry => const MoodLook(
      eyes: 'tristes',
      mouth: 'abierta-chica',
      brows: null,
      symbol: 'gota',
      blinks: false,
      pose: PuppetPose(
        headDrop: 8,
        headTilt: 0.06,
        earsDroop: 0.5,
        crouch: 0.2,
        earFlicks: 0.4,
      ),
    ),
    MascotMood.eating => const MoodLook(
      eyes: 'felices',
      mouth: 'masticando',
      blinks: false,
      chewing: true,
      pose: PuppetPose(headDrop: 6, headSway: 0.05, swayHz: 0.9),
    ),
    // Pensando: cabeza de costado y la mano hacia el mentón.
    MascotMood.thinking => const MoodLook(
      eyes: 'abiertos',
      mouth: 'o',
      symbol: 'pregunta',
      pose: PuppetPose(
        headTilt: -0.13,
        headSway: 0.02,
        swayHz: 0.15,
        armRightUp: 0.55,
      ),
    ),
    // Dormida: respira hondo y lento, la cabeza se va de costado.
    MascotMood.sleeping => const MoodLook(
      eyes: 'cerrados',
      mouth: 'sonrisa',
      brows: null,
      symbol: 'zzz',
      blinks: false,
      pose: PuppetPose(
        breathHz: 0.24,
        breathDepth: 0.03,
        headTilt: 0.17,
        headDrop: 16,
        headSway: 0.015,
        swayHz: 0.12,
        earsDroop: 0.55,
        crouch: 0.3,
        earFlicks: 0,
      ),
    ),
    MascotMood.surprised => const MoodLook(
      eyes: 'sorprendidos',
      mouth: 'o',
      brows: 'sorpresa',
      symbol: 'exclamacion',
      blinks: false,
      pose: PuppetPose(
        bounce: 18,
        bounceHz: 2,
        headDrop: -6,
        earsDroop: -0.45,
        armsUp: 0.35,
        earFlicks: 0,
      ),
    ),
    // Asustada: tiembla, se encoge, orejas abajo y brazos pegados.
    MascotMood.scared => const MoodLook(
      eyes: 'sorprendidos',
      mouth: 'abierta-chica',
      brows: 'sorpresa',
      symbol: 'gota',
      pose: PuppetPose(
        breathHz: 0.9,
        breathDepth: 0.02,
        tremble: 2.5,
        crouch: 1,
        headDrop: 12,
        headSway: 0,
        earsDroop: 0.8,
        armsUp: -0.3,
        earFlicks: 0,
      ),
    ),
    // ¡Uy!: niega con la cabeza.
    MascotMood.wrongAnswer => const MoodLook(
      eyes: 'tristes',
      mouth: 'abierta-chica',
      brows: null,
      symbol: 'gota',
      blinks: false,
      pose: PuppetPose(
        headShake: 0.09,
        headDrop: 10,
        headSway: 0,
        earsDroop: 0.6,
        earFlicks: 0,
      ),
    ),
    MascotMood.greeting => const MoodLook(
      eyes: 'felices',
      mouth: 'abierta-chica',
      blinks: false,
      pose: PuppetPose(headTilt: 0.1, headSway: 0.05, swayHz: 0.5, wave: 1),
    ),
    MascotMood.playing => const MoodLook(
      eyes: 'felices',
      mouth: 'abierta-grande',
      symbol: 'notas',
      blinks: false,
      pose: PuppetPose(
        bounce: 30,
        bounceHz: 1.65,
        headSway: 0.08,
        swayHz: 0.82,
        armsUp: 0.5,
        earsDroop: -0.1,
      ),
    ),
  };
}
