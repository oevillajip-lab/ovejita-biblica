import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Notificaciones (Firebase Cloud Messaging). Registra el teléfono en el
/// servidor y avisa cuando el jugador toca una notificación. Si el juego se
/// compiló sin Firebase, no hace nada.
class PushService {
  PushService._();

  static bool _started = false;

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
      await Firebase.initializeApp();
      final fm = FirebaseMessaging.instance;
      await fm.requestPermission();
      // Token clásico de FCM (el que acepta el envío v1 del servidor).
      // ignore: deprecated_member_use
      final token = await fm.getToken();
      if (token != null) await _register(token);
      // ignore: deprecated_member_use
      fm.onTokenRefresh.listen(_register);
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
    } catch (_) {
      // Sin Firebase configurado: el juego sigue sin notificaciones.
    }
  }

  static Future<void> _register(String token) async {
    try {
      await Supabase.instance.client.rpc<dynamic>(
        'register_push_token',
        params: {'p_token': token},
      );
    } catch (_) {}
  }

  /// Pide al servidor que avise al otro jugador (turno de duelo, amistad).
  static Future<void> notify(String type, Map<String, dynamic> data) async {
    try {
      await Supabase.instance.client.functions.invoke(
        'notificar',
        body: {'type': type, ...data},
      );
    } catch (_) {}
  }
}
