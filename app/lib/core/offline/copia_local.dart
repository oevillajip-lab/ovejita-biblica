import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../errores/errores.dart';
import 'sesion_guardada.dart';

/// Lo que se muestra en una pantalla: lo recién traído del servidor o la
/// última copia guardada en el teléfono ([guardada]: sin conexión).
class Copia {
  const Copia(this.datos, {required this.guardada});

  final Object? datos;
  final bool guardada;
}

/// Pantallas que se ven al instante y sin conexión (rebaño, liga, rankings,
/// desafíos, misiones, logros, jugadores, planes): cada respuesta del
/// servidor queda guardada en el teléfono, y apenas hay conexión se bajan
/// todas por detrás (precargar), aunque nunca se haya entrado.
///
/// La primera vez que se abre una pantalla en cada apertura de la app se
/// muestra lo guardado al instante y lo nuevo se pide por detrás (se ve la
/// próxima vez). Las siguientes (por ejemplo, al recargar después de cobrar
/// un premio) van al servidor, para no mostrar algo viejo. Es solo para
/// mirar: cobrar, pedir amistad o jugar un desafío sigue pasando por el
/// servidor.
abstract final class CopiaLocal {
  /// Lo que se espera al servidor antes de usar la copia, para que ninguna
  /// pantalla quede cargando para siempre.
  static const espera = Duration(seconds: 8);

  /// Pantallas ya abiertas en esta apertura de la app.
  static final _abiertas = <String>{};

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
    // Primera vez en esta apertura: lo guardado, ya; lo nuevo, por detrás.
    if (user != null && _abiertas.add(clave)) {
      final (hay, datos) = await _leer(user.id, clave);
      if (hay) {
        if (conServidor && !state.offline) {
          unawaited(precargar(state, clave, pedir));
        }
        return Copia(datos, guardada: state.offline);
      }
    }
    if (conServidor && !state.offline) {
      try {
        final datos = await pedir().timeout(espera);
        if (user != null) unawaited(_guardar(user.id, clave, datos));
        return Copia(datos, guardada: false);
      } on Object catch (fallo, pila) {
        // Sin respuesta: queda anotado, se confirma la conexión (si se
        // cortó, la app pasa a modo sin conexión) y se usa la copia.
        Errores.anotar(fallo, pila, 'copia_local.$clave');
        unawaited(state.checkConnection());
      }
    }
    if (user == null) return null;
    final (hay, datos) = await _leer(user.id, clave);
    return hay ? Copia(datos, guardada: true) : null;
  }

  /// Baja [clave] del servidor y la guarda (por detrás: sin conexión o si
  /// falla, queda la copia de antes).
  static Future<void> precargar(
    AppState state,
    String clave,
    Future<Object?> Function() pedir,
  ) async {
    final user = state.auth.currentUser;
    if (user == null || state.offline) return;
    try {
      await _guardar(user.id, clave, await pedir().timeout(espera));
    } on Object catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'copia_local.precargar.$clave');
    }
  }

  static String _clave(String userId, String clave) =>
      'copia_pantalla_v1:$userId:$clave';

  static Future<(bool, Object?)> _leer(String userId, String clave) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_clave(userId, clave));
    return raw == null ? (false, null) : (true, jsonDecode(raw));
  }

  static Future<void> _guardar(
    String userId,
    String clave,
    Object? datos,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clave(userId, clave), jsonEncode(datos));
  }

  /// Borra las copias de esta cuenta (al cerrar sesión o borrar la cuenta),
  /// y las que antes se guardaban junto con la sesión.
  static Future<void> borrar(String userId) async {
    _abiertas.clear();
    final prefs = await SharedPreferences.getInstance();
    for (final k in prefs.getKeys().toList()) {
      if (k.startsWith(_clave(userId, ''))) await prefs.remove(k);
    }
    await SesionGuardada.quitar(userId, (k) => k.startsWith('pantalla:'));
  }
}
