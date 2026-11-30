/// Estados de ánimo del personaje. El juego elige uno según lo que pasa
/// (respondió bien, no jugó en días, es de noche...) y el personaje cambia
/// de cara, de símbolo y de movimiento.
enum MascotMood {
  idle('Tranquila'),
  happy('Feliz'),
  celebrating('Celebrando'),
  sad('Triste'),
  hungry('Con hambre'),
  eating('Comiendo'),
  thinking('Pensando'),
  sleeping('Durmiendo'),
  surprised('Sorprendida'),
  scared('Asustada'),
  wrongAnswer('¡Uy!'),
  greeting('Saludando'),
  playing('Jugando');

  const MascotMood(this.label);

  /// Nombre para mostrar en pantallas de prueba.
  final String label;
}
