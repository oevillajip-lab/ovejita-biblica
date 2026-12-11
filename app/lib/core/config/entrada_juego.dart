/// Cómo se arma la entrada de los juegos (app_config 'entrada_juego'): la
/// pantalla con la descripción, la mascota, las fichas (nivel, lámpara,
/// récord), el botón de jugar y el del ranking. Se cambia desde el servidor,
/// sin compilar.
class EntradaJuego {
  const EntradaJuego({
    this.fichas = const ['nivel', 'lampara', 'record'],
    this.enFila = true,
    this.letra = 13,
    this.espacio = 14,
    this.rankingVertical = true,
  });

  /// Las fichas que se ven, en orden: 'nivel', 'lampara', 'record'. La que
  /// no está, no se ve.
  final List<String> fichas;

  /// Todas las fichas en una sola fila (si no, una debajo de la otra).
  final bool enFila;

  /// Tamaño de la letra de las fichas.
  final double letra;

  /// Aire entre las fichas y el botón de jugar.
  final double espacio;

  /// El ranking, abierto desde un juego horizontal, se ve en vertical (al
  /// volver, el juego sigue horizontal).
  final bool rankingVertical;

  static const defaults = EntradaJuego();

  static const _conocidas = {'nivel', 'lampara', 'record'};

  factory EntradaJuego.fromJson(Map<String, dynamic> j) {
    final f = j['fichas'];
    final letra = j['letra'];
    final espacio = j['espacio'];
    return EntradaJuego(
      fichas: f is List
          ? [
              for (final k in f)
                if (_conocidas.contains('$k')) '$k',
            ]
          : defaults.fichas,
      enFila: j['en_fila'] is bool ? j['en_fila'] as bool : defaults.enFila,
      letra: letra is num
          ? letra.toDouble().clamp(10, 22).toDouble()
          : defaults.letra,
      espacio: espacio is num
          ? espacio.toDouble().clamp(0, 48).toDouble()
          : defaults.espacio,
      rankingVertical: j['ranking_vertical'] is bool
          ? j['ranking_vertical'] as bool
          : defaults.rankingVertical,
    );
  }
}
