/// Lleva a cualquier lugar del juego desde un texto del servidor: el botón
/// de un aviso o de una guía ("accion"), una notificación (datos "ir") o un
/// aviso al entrar a un juego. Lo arma el inicio, que es quien abre las
/// pantallas; la lista de destinos está en docs/servidor-control.md.
abstract final class IrA {
  /// La pone el inicio al abrirse.
  static Future<void> Function(String destino)? abrir;

  /// Lleva a [destino] (si el inicio todavía no está, no hace nada).
  static Future<void> ir(String destino) async => abrir?.call(destino);
}
