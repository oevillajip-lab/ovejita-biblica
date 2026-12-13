import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../errores/errores.dart';

/// Acciones que no esperan al servidor: la pantalla ya cambió al tocar
/// (leído, borrado, hecho) y esto le avisa al servidor por detrás. Sin
/// conexión, o si falla, queda guardada en el teléfono y se manda cuando
/// vuelve internet. Solo para funciones que se pueden repetir sin daño
/// (marcar leído, borrar un aviso…): nunca premios.
class ColaAcciones {
  ColaAcciones._();

  static String _clave(String usuario) => 'cola_acciones_v1:$usuario';

  /// Se está vaciando (no se manda dos veces lo mismo a la vez).
  static Future<void>? _vaciando;

  /// Manda [fn] al servidor por detrás; si no se puede, la guarda.
  static void enviar(
    SupabaseClient cliente,
    String? usuario,
    bool sinConexion,
    String fn, [
    Map<String, dynamic>? params,
  ]) {
    if (usuario == null) return;
    final accion = {'fn': fn, 'params': ?params};
    unawaited(() async {
      if (!sinConexion) {
        try {
          await cliente.rpc<dynamic>(fn, params: params);
          return;
        } catch (fallo, pila) {
          Errores.anotar(fallo, pila, 'cola_acciones.$fn');
        }
      }
      final prefs = await SharedPreferences.getInstance();
      final lista = _leer(prefs, usuario)..add(accion);
      await prefs.setString(_clave(usuario), jsonEncode(lista));
    }());
  }

  /// Manda lo guardado, en orden (al volver la conexión).
  static Future<void> vaciar(SupabaseClient cliente, String? usuario) {
    if (usuario == null) return Future.value();
    return _vaciando ??= () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final lista = _leer(prefs, usuario);
        var enviadas = 0;
        for (final a in lista) {
          try {
            await cliente.rpc<dynamic>(
              a['fn'] as String,
              params: (a['params'] as Map?)?.cast<String, dynamic>(),
            );
            enviadas++;
          } catch (fallo, pila) {
            // Sigue sin poder: se queda para la próxima.
            Errores.anotar(fallo, pila, 'cola_acciones.vaciar');
            break;
          }
        }
        final quedan = lista.sublist(enviadas);
        if (quedan.isEmpty) {
          await prefs.remove(_clave(usuario));
        } else {
          await prefs.setString(_clave(usuario), jsonEncode(quedan));
        }
      } finally {
        _vaciando = null;
      }
    }();
  }

  static List<Map<String, dynamic>> _leer(
    SharedPreferences prefs,
    String usuario,
  ) {
    final raw = prefs.getString(_clave(usuario));
    if (raw == null) return [];
    try {
      return [
        for (final a in jsonDecode(raw) as List)
          if (a is Map && a['fn'] is String) Map<String, dynamic>.from(a),
      ];
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'cola_acciones.leer');
      return [];
    }
  }
}
