import 'dart:async';

import '../app_state.dart';
import '../errores/errores.dart';
import 'sesion_guardada.dart';

/// Lo que se muestra en una pantalla: lo recién traído del servidor o la
/// última copia guardada en el teléfono ([guardada]).
class Copia {
  const Copia(this.datos, {required this.guardada});

  final Object? datos;
  final bool guardada;
}

/// Pantallas que se tienen que poder abrir sin conexión (logros, misiones,
/// amigos y desafíos): cada vez que el servidor responde, la respuesta queda
/// guardada en el teléfono; sin conexión se muestra esa copia. Es solo para
/// mirar: cobrar premios, pedir amistad o jugar un desafío sigue pasando por
/// el servidor.
abstract final class CopiaLocal {
  /// Lo que se espera al servidor antes de usar la copia, para que ninguna
  /// pantalla quede cargando para siempre.
  static const espera = Duration(seconds: 8);

  /// Pide [pedir] al servidor y guarda la respuesta como [clave]. Si no hay
  /// conexión (o no responde a tiempo), devuelve la última copia guardada; si
  /// nunca se guardó nada, null.
  /// Con [conServidor] en false va directo a la copia (por ejemplo, si
  /// otra consulta de la misma pantalla recién falló).
  static Future<Copia?> traer(
    AppState state,
    String clave,
    Future<Object?> Function() pedir, {
    bool conServidor = true,
  }) async {
    final user = state.auth.currentUser;
    if (conServidor && !state.offline) {
      try {
        final datos = await pedir().timeout(espera);
        if (user != null) {
          unawaited(SesionGuardada.merge(user.id, {_clave(clave): datos}));
        }
        return Copia(datos, guardada: false);
      } on Object catch (fallo, pila) {
        // Sin respuesta: queda anotado, se confirma la conexión (si se
        // cortó, la app pasa a modo sin conexión) y se usa la copia.
        Errores.anotar(fallo, pila, 'copia_local.$clave');
        unawaited(state.checkConnection());
      }
    }
    if (user == null) return null;
    final saved = await SesionGuardada.load(user.id);
    if (saved == null || !saved.containsKey(_clave(clave))) return null;
    return Copia(saved[_clave(clave)], guardada: true);
  }

  static String _clave(String clave) => 'pantalla:$clave';
}
