import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../errores/errores.dart';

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
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_preferences.load');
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

  /// Recordatorios del reto diario y avisos de desafíos.
  bool get notifications => _get(_kNotifications, true);
  Future<void> setNotifications(bool v) => _set(_kNotifications, v);

  /// Efectos de sonido (botones, aciertos, errores).
  bool get sounds => _get(_kSounds, true);
  Future<void> setSounds(bool v) => _set(_kSounds, v);

  /// Música de fondo.
  bool get music => _get(_kMusic, true);
  Future<void> setMusic(bool v) => _set(_kMusic, v);

  // ----- Biblia -----
  static const _kBibleFont = 'pref_biblia_letra';
  static const _kBibleLast = 'pref_biblia_ultimo';
  static const _kBibleVersion = 'pref_biblia_version';

  final Map<String, Object> _cacheOther = {};

  /// Tamaño de letra al leer la Biblia.
  double get bibleFontSize =>
      (_cacheOther[_kBibleFont] as double?) ??
      _prefs?.getDouble(_kBibleFont) ??
      19;

  Future<void> setBibleFontSize(double v) async {
    _cacheOther[_kBibleFont] = v;
    notifyListeners();
    await _prefs?.setDouble(_kBibleFont, v);
  }

  /// Último capítulo leído, como "GEN:1" (null si nunca leyó).
  String? get bibleLastRead =>
      (_cacheOther[_kBibleLast] as String?) ?? _prefs?.getString(_kBibleLast);

  Future<void> setBibleLastRead(String v) async {
    _cacheOther[_kBibleLast] = v;
    notifyListeners();
    await _prefs?.setString(_kBibleLast, v);
  }

  /// Versión de la Biblia elegida (id de versiones.json; null = la de
  /// siempre).
  String? get bibleVersion =>
      (_cacheOther[_kBibleVersion] as String?) ??
      _prefs?.getString(_kBibleVersion);

  Future<void> setBibleVersion(String v) async {
    _cacheOther[_kBibleVersion] = v;
    notifyListeners();
    await _prefs?.setString(_kBibleVersion, v);
  }

  // ----- Rango de edad recordado -----
  static const _kLastAge = 'pref_ultima_edad';

  /// Último rango de edad del jugador. Se usa al abrir la app, antes de
  /// conectarse, para que la portada salga ya con su estilo y no cambie
  /// delante de sus ojos.
  String? get lastAgeGroup =>
      (_cacheOther[_kLastAge] as String?) ?? _prefs?.getString(_kLastAge);

  Future<void> setLastAgeGroup(String v) async {
    _cacheOther[_kLastAge] = v;
    await _prefs?.setString(_kLastAge, v);
  }

  // ----- Mapa (aventura) -----
  static const _kMapDone = 'pref_mapa_completadas';

  /// Cantidad de paradas del mapa completadas, en orden (por ahora se guarda
  /// en el teléfono; pasará al servidor cuando las paradas den premios).
  int get mapStopsDone =>
      (_cacheOther[_kMapDone] as int?) ?? _prefs?.getInt(_kMapDone) ?? 0;

  Future<void> setMapStopsDone(int v) async {
    _cacheOther[_kMapDone] = v;
    notifyListeners();
    await _prefs?.setInt(_kMapDone, v);
  }

  static const _kAvisosMensajes = 'pref_avisos_mensajes';

  /// Avisos en el teléfono de los mensajes del rebaño y de amigos (también
  /// se guarda en el servidor, que es el que avisa).
  bool get avisosMensajes => _get(_kAvisosMensajes, true);

  Future<void> setAvisosMensajes(bool v) => _set(_kAvisosMensajes, v);

  static const _kAlbumStops = 'pref_album_paradas';

  /// Mayor avance del mapa en cualquiera de las partidas (lo usa el álbum,
  /// que es colección y no se pierde al cambiar de grupo de edad).
  int get albumStops =>
      (_cacheOther[_kAlbumStops] as int?) ?? _prefs?.getInt(_kAlbumStops) ?? 0;

  Future<void> setAlbumStops(int v) async {
    _cacheOther[_kAlbumStops] = v;
    notifyListeners();
    await _prefs?.setInt(_kAlbumStops, v);
  }

  /// Vibración con golpes, caídas y errores.
  bool get vibration => _get(_kVibration, true);
  Future<void> setVibration(bool v) => _set(_kVibration, v);

  /// Todo vuelve a como viene el juego (al cerrar sesión o borrar la
  /// cuenta): quien entre después no se encuentra el juego sin música ni lo
  /// de la otra persona.
  Future<void> reiniciar() async {
    const claves = [
      _kNotifications,
      _kSounds,
      _kMusic,
      _kVibration,
      _kBibleFont,
      _kBibleLast,
      _kBibleVersion,
      _kLastAge,
      _kMapDone,
      _kAvisosMensajes,
      _kAlbumStops,
    ];
    _cache.clear();
    _cacheOther.clear();
    for (final k in claves) {
      await _prefs?.remove(k);
    }
    notifyListeners();
  }
}
