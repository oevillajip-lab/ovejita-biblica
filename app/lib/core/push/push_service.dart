import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      final fm = FirebaseMessaging.instance;
      final permiso = await fm.requestPermission();
      permitidas.value =
          permiso.authorizationStatus == AuthorizationStatus.authorized ||
          permiso.authorizationStatus == AuthorizationStatus.provisional;
      // Registro con el ID de instalación de Firebase (FID): el servidor lo
      // usa como destino de los avisos. Se escucha antes de registrar.
      fm.onRegistered.listen(_register);
      fm.onUnregistered.listen(_unregister);
      await fm.register();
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
        params: {'p_token': token},
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'push_service.register');
    }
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
