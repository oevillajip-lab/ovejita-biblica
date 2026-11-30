/// Mini historias para niños: escenas cortas con los personajes de cada zona.
/// Viven en el servidor (contenido/historias.json); ver StoryCatalog.
class Momento {
  const Momento(this.texto, {this.quien, this.fondo});

  /// Personaje que habla (id de personajes.json). Si es null, cuenta Ovi.
  final String? quien;
  final String texto;

  /// Fondo distinto para este momento (si no, el de la historia).
  final String? fondo;
}

class Historia {
  const Historia(this.zona, this.titulo, this.fondo, this.momentos);

  final String zona;
  final String titulo;
  final String fondo;
  final List<Momento> momentos;
}
