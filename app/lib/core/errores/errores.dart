import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../interfaz/interfaz.dart';

/// Registro de errores de la app.
///
/// Todo error que no sea "sin conexión" se anota acá y se manda al servidor
/// (tabla errores_app) apenas haya sesión e internet. Así se ven las fallas
/// de todos los jugadores sin esperar a que alguien avise.
///
/// Uso en un `catch`:
/// ```dart
/// } catch (e, st) {
///   Errores.anotar(e, st, 'rebano.cargar');
///   // ...lo que hace la pantalla cuando falla (mostrar lo guardado, etc.)
/// }
/// ```
class Errores {
  Errores._();

  static const _clave = 'errores_pendientes_v1';
  static const _maxPendientes = 30;

  static final List<Map<String, Object?>> _pendientes = [];
  static Future<void>? _carga;
  static bool _activo = false;
  static Timer? _envio;
  static String _version = '';

  /// Captura los errores que se escapan de cualquier lado (pantallas,
  /// futuros sin esperar, código nativo). Se llama una vez en `main`.
  /// Hasta que se llama (en las pruebas automáticas, nunca) los errores
  /// solo se muestran en la consola.
  static void instalar() {
    _activo = true;
    final anterior = FlutterError.onError;
    FlutterError.onError = (detalles) {
      anotar(detalles.exception, detalles.stack, 'flutter');
      anterior?.call(detalles);
    };
    PlatformDispatcher.instance.onError = (error, pila) {
      anotar(error, pila, 'sin_atrapar');
      return true;
    };
    unawaited(_cargar());
  }

  /// Los errores de conexión son normales (el juego anda sin internet):
  /// no se registran.
  static bool esDeConexion(Object e) =>
      e is SocketException ||
      e is TimeoutException ||
      e is HandshakeException ||
      e is http.ClientException ||
      e is AuthRetryableFetchException;

  /// Anota un error. [donde] dice en qué parte pasó ("rebano.cargar").
  static void anotar(Object e, StackTrace? pila, String donde) {
    if (esDeConexion(e)) return;
    debugPrint('Error en $donde: $e');
    if (!_activo) return;
    final mensaje = _mensaje(e);
    final existente = _pendientes.where(
      (p) => p['donde'] == donde && p['mensaje'] == mensaje,
    );
    if (existente.isNotEmpty) {
      final p = existente.first;
      p['veces'] = ((p['veces'] as int?) ?? 1) + 1;
    } else {
      if (_pendientes.length >= _maxPendientes) _pendientes.removeAt(0);
      _pendientes.add({
        'donde': donde,
        'mensaje': mensaje,
        'pila': _recortar(pila),
        'veces': 1,
      });
    }
    unawaited(_guardar());
    _envio?.cancel();
    _envio = Timer(const Duration(seconds: 5), () => unawaited(enviar()));
  }

  /// Manda lo pendiente. Se llama solo; también al entrar con sesión.
  static Future<void> enviar() async {
    if (!_activo) return;
    await _cargar();
    if (_pendientes.isEmpty) return;
    final cliente = Supabase.instance.client;
    if (cliente.auth.currentUser == null) return;
    if (_version.isEmpty) {
      _version = (await PackageInfo.fromPlatform()).version;
    }
    final lote = _pendientes.take(20).toList();
    try {
      await cliente.rpc<dynamic>(
        'registrar_errores',
        params: {
          'p_lista': [
            for (final p in lote) {...p, 'version': _version},
          ],
        },
      );
      _pendientes.removeWhere(lote.contains);
      await _guardar();
    } catch (e) {
      // Sin conexión u otra falla al mandar: queda guardado y se reintenta
      // en el próximo error o al volver a entrar. No se anota (sería un
      // error sobre el registro de errores, que se repetiría sin fin).
      debugPrint('No se pudieron mandar los errores: $e');
    }
  }

  static String _mensaje(Object e) {
    final texto = e is PostgrestException
        ? Interfaz.f(
            'errores.errores.postgrestexception',
            'PostgrestException({1}): {2}',
            [e.code, e.message],
          )
        : '${e.runtimeType}: $e';
    return texto.length > 500 ? texto.substring(0, 500) : texto;
  }

  static String _recortar(StackTrace? pila) {
    if (pila == null) return '';
    final lineas = pila.toString().split('\n').take(25).join('\n');
    return lineas.length > 4000 ? lineas.substring(0, 4000) : lineas;
  }

  static Future<void> _cargar() => _carga ??= _leer();

  static Future<void> _leer() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_clave);
    if (raw == null) return;
    final guardados = (jsonDecode(raw) as List).whereType<Map>().map(
      (m) => Map<String, Object?>.from(m),
    );
    _pendientes.insertAll(0, guardados);
    while (_pendientes.length > _maxPendientes) {
      _pendientes.removeAt(0);
    }
  }

  static Future<void> _guardar() async {
    await _cargar();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clave, jsonEncode(_pendientes));
  }
}
