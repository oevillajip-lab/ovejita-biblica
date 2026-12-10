import 'package:material_ui/material_ui.dart';

import '../interfaz/interfaz.dart';
import '../ui/game_dialog.dart';

/// Lo que es competencia o de jugar con otros (liga, desafíos, ranking,
/// rebaño, amigos) solo funciona con buena conexión: sin red o con señal
/// mala el botón se ve apagado y no deja entrar. La lista viene del
/// servidor (app_config 'conexion' → solo_en_linea), sin compilar.
abstract final class SoloEnLinea {
  static const _deFabrica = {
    'liga',
    'ligas',
    'desafios',
    'ranking',
    'ranking_rebanos',
    'rebano',
    'amigos',
  };

  static Set<String> _destinos = _deFabrica;

  /// Toma la lista del servidor (si no viene, queda la de fábrica).
  static void configurar(Map<String, dynamic> conexion) {
    final lista = conexion['solo_en_linea'];
    _destinos = lista is List ? {for (final d in lista) '$d'} : _deFabrica;
  }

  /// ¿[destino] (un botón del inicio o «liga», «zona:egipto»…) necesita
  /// conexión?
  static bool necesita(String destino) =>
      _destinos.contains(destino.split(':').first.trim());

  /// El aviso al tocar algo apagado.
  static void avisar(BuildContext context) => showGameToast(
    context,
    Interfaz.t(
      'conexion.solo_en_linea',
      'Esto es para jugar con otros: necesita buena conexión. Vuelve a intentarlo cuando mejore la señal.',
    ),
  );
}

/// Se ve apagado (en gris y más claro): algo que ahora no se puede usar.
class Apagado extends StatelessWidget {
  const Apagado({super.key, required this.apagado, required this.child});

  final bool apagado;
  final Widget child;

  static const _gris = ColorFilter.matrix([
    0.33, 0.33, 0.33, 0, 0, //
    0.33, 0.33, 0.33, 0, 0, //
    0.33, 0.33, 0.33, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) => apagado
      ? Opacity(
          opacity: 0.55,
          child: ColorFiltered(colorFilter: _gris, child: child),
        )
      : child;
}
