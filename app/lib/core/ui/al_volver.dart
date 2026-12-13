import 'package:material_ui/material_ui.dart';

/// Sigue las pantallas que se abren y se cierran (va en el Navigator de la
/// app). Con [AlVolver], una pantalla se entera cuando se cierra la que
/// tenía encima.
final RouteObserver<ModalRoute<void>> rutasObservadas =
    RouteObserver<ModalRoute<void>>();

/// Una pantalla con datos que cambian en otras: al volver a ella (se cerró
/// la de encima) llama a [alVolver] para ponerse al día sola, sin que el
/// jugador tenga que salir y entrar.
mixin AlVolver<T extends StatefulWidget> on State<T> implements RouteAware {
  ModalRoute<void>? _ruta;

  /// Se cerró la pantalla de encima: refrescar lo que pudo cambiar (sin
  /// borrar lo que ya se ve mientras llega lo nuevo).
  void alVolver();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ruta = ModalRoute.of(context);
    if (ruta != null && ruta != _ruta) {
      if (_ruta != null) rutasObservadas.unsubscribe(this);
      _ruta = ruta;
      rutasObservadas.subscribe(this, ruta);
    }
  }

  @override
  void dispose() {
    if (_ruta != null) rutasObservadas.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() {
    if (mounted) alVolver();
  }

  @override
  void didPush() {}

  @override
  void didPop() {}

  @override
  void didPushNext() {}
}
