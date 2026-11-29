import '../../../core/mascot/mascot_mood.dart';

/// Cómo se ve y se mueve el personaje en cada estado de ánimo.
/// Los nombres de ojos, bocas, cejas y símbolos son los archivos PNG de las
/// carpetas `cara/`, `comun/bocas/` y `comun/simbolos/`.
class MoodLook {
  const MoodLook({
    required this.eyes,
    required this.mouth,
    this.brows = 'normal',
    this.symbol,
    this.bounce = 0,
    this.bounceSeconds = 0.9,
    this.armsUp = 0,
    this.wave = false,
    this.earsDroop = 0,
    this.breatheSeconds = 2.6,
    this.blinks = true,
    this.chewing = false,
  });

  /// Ojos: el archivo es `ojos-<nombre>.png`.
  final String eyes;

  /// Archivo de boca.
  final String mouth;

  /// Cejas: archivo `cejas-<nombre>.png` (solo personajes con cejas).
  /// `null` = sin cejas aparte, porque
  /// esos ojos ya traen las cejas dibujadas.
  final String? brows;

  /// Símbolo flotante sobre la cabeza.
  final String? symbol;

  /// Altura del salto en unidades del lienzo (0 = no salta).
  final double bounce;
  final double bounceSeconds;

  /// Cuánto levanta los brazos (0 a 1).
  final double armsUp;

  /// Saluda con el brazo derecho.
  final bool wave;

  /// Cuánto bajan las orejas (0 a 1).
  final double earsDroop;

  /// Duración de una respiración completa.
  final double breatheSeconds;

  final bool blinks;
  final bool chewing;

  static MoodLook of(MascotMood mood) => switch (mood) {
    MascotMood.idle => const MoodLook(eyes: 'abiertos', mouth: 'sonrisa'),
    MascotMood.happy => const MoodLook(
      eyes: 'felices',
      mouth: 'abierta-grande',
      symbol: 'corazon',
      bounce: 22,
      blinks: false,
    ),
    MascotMood.celebrating => const MoodLook(
      eyes: 'felices',
      mouth: 'abierta-grande',
      symbol: 'brillos',
      bounce: 55,
      bounceSeconds: 0.7,
      armsUp: 1,
      blinks: false,
    ),
    MascotMood.sad => const MoodLook(
      eyes: 'tristes',
      mouth: 'triste',
      brows: null,
      earsDroop: 1,
      breatheSeconds: 3.4,
      blinks: false,
    ),
    MascotMood.hungry => const MoodLook(
      eyes: 'tristes',
      mouth: 'abierta-chica',
      brows: null,
      symbol: 'gota',
      earsDroop: 0.5,
      blinks: false,
    ),
    MascotMood.eating => const MoodLook(
      eyes: 'felices',
      mouth: 'masticando',
      blinks: false,
      chewing: true,
    ),
    MascotMood.thinking => const MoodLook(
      eyes: 'abiertos',
      mouth: 'o',
      symbol: 'pregunta',
    ),
    MascotMood.sleeping => const MoodLook(
      eyes: 'cerrados',
      mouth: 'sonrisa',
      brows: null,
      symbol: 'zzz',
      breatheSeconds: 4,
      blinks: false,
    ),
    MascotMood.surprised => const MoodLook(
      eyes: 'sorprendidos',
      mouth: 'o',
      brows: 'sorpresa',
      symbol: 'exclamacion',
      bounce: 18,
      bounceSeconds: 0.5,
      blinks: false,
    ),
    MascotMood.wrongAnswer => const MoodLook(
      eyes: 'tristes',
      mouth: 'abierta-chica',
      brows: null,
      symbol: 'gota',
      earsDroop: 0.6,
      blinks: false,
    ),
    MascotMood.greeting => const MoodLook(
      eyes: 'felices',
      mouth: 'abierta-chica',
      wave: true,
      blinks: false,
    ),
    MascotMood.playing => const MoodLook(
      eyes: 'felices',
      mouth: 'abierta-grande',
      symbol: 'notas',
      bounce: 30,
      bounceSeconds: 0.6,
      armsUp: 0.5,
      blinks: false,
    ),
  };
}
