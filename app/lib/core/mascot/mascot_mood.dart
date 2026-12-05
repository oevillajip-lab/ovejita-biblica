import '../interfaz/interfaz.dart';

/// Estados de ánimo del personaje. El juego elige uno según lo que pasa
/// (respondió bien, no jugó en días, es de noche...) y el personaje cambia
/// de cara, de símbolo y de movimiento.
enum MascotMood {
  idle,
  happy,
  celebrating,
  sad,
  hungry,
  eating,
  thinking,
  sleeping,
  surprised,
  scared,
  wrongAnswer,
  greeting,
  playing;

  /// Nombre para mostrar en pantallas de prueba.
  String get label => switch (this) {
    idle => Interfaz.t('mascot.mascot_mood.tranquila', 'Tranquila'),
    happy => Interfaz.t('mascot.mascot_mood.feliz', 'Feliz'),
    celebrating => Interfaz.t('mascot.mascot_mood.celebrando', 'Celebrando'),
    sad => Interfaz.t('mascot.mascot_mood.triste', 'Triste'),
    hungry => Interfaz.t('mascot.mascot_mood.con_hambre', 'Con hambre'),
    eating => Interfaz.t('mascot.mascot_mood.comiendo', 'Comiendo'),
    thinking => Interfaz.t('mascot.mascot_mood.pensando', 'Pensando'),
    sleeping => Interfaz.t('mascot.mascot_mood.durmiendo', 'Durmiendo'),
    surprised => Interfaz.t('mascot.mascot_mood.sorprendida', 'Sorprendida'),
    scared => Interfaz.t('mascot.mascot_mood.asustada', 'Asustada'),
    wrongAnswer => Interfaz.t('mascot.mascot_mood.uy', '¡Uy!'),
    greeting => Interfaz.t('mascot.mascot_mood.saludando', 'Saludando'),
    playing => Interfaz.t('mascot.mascot_mood.jugando', 'Jugando'),
  };
}
