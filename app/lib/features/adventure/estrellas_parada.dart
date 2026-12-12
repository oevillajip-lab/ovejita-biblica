/// Cómo se dibujan las estrellas debajo de cada parada hecha del mapa. Sale
/// de mapa.json («estrellas_paradas» para todo el mapa y, si hace falta, el
/// mismo campo dentro de un mundo para corregir solo ese), así se ajusta
/// sin compilar. Las medidas son proporciones del tamaño de la parada.
class EstrellasParada {
  const EstrellasParada({
    this.ver = true,
    this.tamano = 0.42,
    this.abajo = 0.3,
    this.ancho = 0.2,
  });

  /// Lee el campo de mapa.json; lo que falta lo toma de [base].
  factory EstrellasParada.leer(
    Object? j, [
    EstrellasParada base = const EstrellasParada(),
  ]) {
    if (j is! Map) return base;
    double n(String k, double actual, double min, double max) =>
        j[k] is num ? (j[k] as num).toDouble().clamp(min, max) : actual;
    return EstrellasParada(
      ver: j['ver'] is bool ? j['ver'] as bool : base.ver,
      tamano: n('tamano', base.tamano, 0.1, 1),
      abajo: n('abajo', base.abajo, -1, 1),
      ancho: n('ancho', base.ancho, 0, 1),
    );
  }

  /// Si se muestran.
  final bool ver;

  /// Alto de cada estrella.
  final double tamano;

  /// Cuánto bajan del borde de la parada (negativo: suben).
  final double abajo;

  /// Cuánto se sale la fila de estrellas por cada costado.
  final double ancho;
}
