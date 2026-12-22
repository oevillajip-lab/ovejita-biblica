// Versión web de app/lib/core/push/push_service.dart (ver web_app/LEEME.md).
import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:web/web.dart' as web;

import '../errores/errores.dart';

/// Notificaciones (Firebase Cloud Messaging). Registra el teléfono en el
/// servidor y avisa cuando el jugador toca una notificación. Si el juego se
/// compiló sin Firebase, no hace nada.
class PushService {
  PushService._();

  static bool _started = false;
  static int _intentos = 0;

  /// Si el teléfono deja mostrar notificaciones (null: todavía no se sabe).
  static final ValueNotifier<bool?> permitidas = ValueNotifier(null);

  /// [onOpen] se llama al tocar una notificación (con sus datos);
  /// [onForeground] cuando llega con el juego abierto.
  static Future<void> start({
    required void Function(Map<String, dynamic> data) onOpen,
    required void Function(String title, String body, Map<String, dynamic> data)
    onForeground,
  }) async {
    if (_started) return;
    _started = true;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: _opciones);
      }
      // Web: el permiso se pide con un toque (el aviso «Activa los avisos»
      // de instalar.js; en iPhone no hay otra forma). Hasta entonces no se
      // registra ni se muestra «Notificaciones apagadas».
      await _permisoDado();
      permitidas.value = true;
      final fm = FirebaseMessaging.instance;
      // Registro con el ID de instalación de Firebase (FID): el servidor lo
      // usa como destino de los avisos. Se escucha antes de registrar.
      fm.onRegistered.listen(_register);
      fm.onUnregistered.listen(_unregister);
      await fm.register(
        vapidKey: _vapid,
        serviceWorkerScriptPath: 'firebase-messaging-sw.js',
      );
      FirebaseMessaging.onMessage.listen((m) {
        onForeground(
          m.notification?.title ?? '',
          m.notification?.body ?? '',
          m.data,
        );
      });
      FirebaseMessaging.onMessageOpenedApp.listen((m) => onOpen(m.data));
      final first = await fm.getInitialMessage();
      if (first != null) onOpen(first.data);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'push_service.start');
      // Falló el registro (sin conexión, Firebase ocupado…): se vuelve a
      // intentar más tarde, unas pocas veces, para no quedar sin avisos.
      _started = false;
      if (_intentos < 5) {
        _intentos++;
        Timer(
          Duration(seconds: 30 * _intentos),
          () => unawaited(start(onOpen: onOpen, onForeground: onForeground)),
        );
      }
    }
  }

  static Future<void> _unregister(String fid) async {
    try {
      await Supabase.instance.client.rpc<dynamic>(
        'unregister_push_token',
        params: {'p_token': fid},
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'push_service.unregister');
    }
  }

  static Future<void> _register(String token) async {
    try {
      await Supabase.instance.client.rpc<dynamic>(
        'register_push_token',
        params: {'p_token': token, 'p_plataforma': 'web'},
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'push_service.register');
    }
  }

  /// Configuración pública de la app web de Firebase (no es secreta).
  static const _opciones = FirebaseOptions(
    apiKey: 'AIzaSyD5nrYpzNZBz4K-Cb7dItiCicvlQk0_VdU',
    authDomain: 'ovi-notificaciones-f34ba.firebaseapp.com',
    projectId: 'ovi-notificaciones-f34ba',
    storageBucket: 'ovi-notificaciones-f34ba.firebasestorage.app',
    messagingSenderId: '361341157021',
    appId: '1:361341157021:web:23fa3c2db2703124a91e74',
  );

  /// Clave pública de los avisos web (Firebase → Cloud Messaging).
  static const _vapid =
      'BJ6cmrpGrIwfiOq6ECN92FwPSk4TvtBo7saiOkRyqRJaeD3FyBEmXYOOiaRqJJeVbFhEsFlQNapH1pjMMaBADqk';

  /// Espera a que el navegador deje mostrar avisos: ya dado, o cuando el
  /// jugador toca «Activar avisos» (instalar.js manda «ovi-avisos»).
  static Future<void> _permisoDado() {
    // Navegador sin avisos (iPhone sin Ovi en la pantalla de inicio, que es
    // donde Apple los permite): no hay nada que esperar ni que registrar.
    if (!globalContext.has('Notification')) return Completer<void>().future;
    if (web.Notification.permission == 'granted') return Future.value();
    final listo = Completer<void>();
    web.window.addEventListener(
      'ovi-avisos',
      ((web.Event _) {
        if (!listo.isCompleted) listo.complete();
      }).toJS,
    );
    return listo.future;
  }

  /// Pide al servidor que avise al otro jugador (turno de desafío, amistad).
  static Future<void> notify(String type, Map<String, dynamic> data) async {
    try {
      await Supabase.instance.client.functions.invoke(
        'notificar',
        body: {'type': type, ...data},
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'push_service.notify');
    }
  }
}
