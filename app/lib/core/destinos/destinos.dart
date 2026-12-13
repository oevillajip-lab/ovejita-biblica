/// El ÚNICO que sabe llegar a un lugar del juego. Todo lo que dice «pasó
/// algo» (la campanita, la notificación del teléfono con el juego abierto o
/// cerrado, un cartel de «Ganaste», un botón de un aviso o de una guía)
/// termina acá, con el destino que manda el servidor, y lleva exactamente a
/// eso.
///
/// Un destino es un texto `tipo:id[,id…]`: `logro:mundo_caida_5`,
/// `accesorio:bufanda_roja`, `amistad:<jugador>`, `desafio:12`,
/// `rebano_invitacion:3`, `mensajes:<jugador>`, `zona:egipto`, `juego:honda`,
/// `retos`, `avisos`… Lo arma el inicio, que es quien abre las pantallas; la
/// lista está en docs/servidor-control.md.
abstract final class Destinos {
  /// La pone el inicio al abrirse.
  static Future<void> Function(String destino)? abrir;

  /// Lleva a [destino] (si el inicio todavía no está, no hace nada).
  static Future<void> ir(String destino) async => abrir?.call(destino);

  /// Parte un destino en su tipo y sus ids: `logro:a,b` → (`logro`, [a, b]).
  static (String, List<String>) partir(String destino) {
    final i = destino.indexOf(':');
    if (i < 0) return (destino.trim(), const []);
    return (
      destino.substring(0, i).trim(),
      [
        for (final x in destino.substring(i + 1).split(','))
          if (x.trim().isNotEmpty) x.trim(),
      ],
    );
  }
}
