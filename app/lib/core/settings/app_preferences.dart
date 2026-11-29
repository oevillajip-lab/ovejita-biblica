import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencias del jugador que se guardan en el teléfono (no son datos
/// sensibles): notificaciones, sonidos, música y vibración.
class AppPreferences extends ChangeNotifier {
  AppPreferences._(this._prefs);

  final SharedPreferences? _prefs;

  static const _kNotifications = 'pref_notificaciones';
  static const _kSounds = 'pref_sonidos';
  static const _kMusic = 'pref_musica';
  static const _kVibration = 'pref_vibracion';

  static Future<AppPreferences> load() async {
    try {
      return AppPreferences._(await SharedPreferences.getInstance());
    } catch (_) {
      // Si el almacenamiento falla, se usan los valores por defecto.
      return AppPreferences._(null);
    }
  }

  /// Sin guardar en el teléfono (pruebas o si el almacenamiento falla).
  factory AppPreferences.memory() => AppPreferences._(null);

  final Map<String, bool> _cache = {};

  bool _get(String key, bool fallback) =>
      _cache[key] ?? _prefs?.getBool(key) ?? fallback;

  Future<void> _set(String key, bool value) async {
    _cache[key] = value;
    notifyListeners();
    await _prefs?.setBool(key, value);
  }

  /// Recordatorios del reto diario y avisos de duelos.
  bool get notifications => _get(_kNotifications, true);
  Future<void> setNotifications(bool v) => _set(_kNotifications, v);

  /// Efectos de sonido (botones, aciertos, errores).
  bool get sounds => _get(_kSounds, true);
  Future<void> setSounds(bool v) => _set(_kSounds, v);

  /// Música de fondo.
  bool get music => _get(_kMusic, true);
  Future<void> setMusic(bool v) => _set(_kMusic, v);

  /// Vibración al acertar o equivocarse.
  bool get vibration => _get(_kVibration, true);
  Future<void> setVibration(bool v) => _set(_kVibration, v);
}
