import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Última copia de los datos de la cuenta (perfil, ovejita, partida,
/// accesorios y minijuegos) para poder entrar y jugar sin conexión. Es solo
/// para mostrar: el servidor sigue siendo el único que decide monedas y
/// premios, y al volver internet todo se reemplaza por lo del servidor.
class SesionGuardada {
  SesionGuardada._();

  static String _key(String userId) => 'sesion_guardada_v1:$userId';

  static Future<Map<String, dynamic>?> load(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(userId));
    if (raw == null) return null;
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  /// Junta [parts] con lo que ya estaba guardado.
  /// Los guardados van de a uno: dos al mismo tiempo no se pisan.
  static Future<void> _fila = Future.value();

  static Future<void> merge(String userId, Map<String, dynamic> parts) {
    final paso = _fila.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      final current = await load(userId) ?? <String, dynamic>{};
      current.addAll(parts);
      await prefs.setString(_key(userId), jsonEncode(current));
    });
    // Quien llama recibe el error; la fila sigue para los próximos.
    _fila = paso.then((_) {}, onError: (Object _) {});
    return paso;
  }

  /// Saca de la copia las partes cuyo nombre cumple [que] (lo que ya no se
  /// guarda acá).
  static Future<void> quitar(String userId, bool Function(String) que) {
    final paso = _fila.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      final current = await load(userId);
      if (current == null) return;
      final antes = current.length;
      current.removeWhere((k, _) => que(k));
      if (current.length != antes) {
        await prefs.setString(_key(userId), jsonEncode(current));
      }
    });
    _fila = paso.then((_) {}, onError: (Object _) {});
    return paso;
  }

  /// Borra la copia de esta cuenta del teléfono (al cerrar sesión o borrar
  /// la cuenta).
  static Future<void> borrar(String userId) {
    final paso = _fila.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key(userId));
    });
    _fila = paso.then((_) {}, onError: (Object _) {});
    return paso;
  }
}
