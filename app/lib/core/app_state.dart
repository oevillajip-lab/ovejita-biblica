import 'auth/auth_service.dart';

import 'characters/character_definition.dart';
import 'characters/character_repository.dart';

import 'config/remote_config.dart';
import 'content/juegos_datos.dart';
import 'content/personajes.dart';
import 'content/story_catalog.dart';

import 'dart:async';

import 'mascot/mascot.dart';
import 'mascot/mascot_repository.dart';
import 'offline/lamparas.dart';
import 'offline/partidas_pendientes.dart';
import 'offline/sesion_guardada.dart';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'errores/errores.dart';

import 'profile/age_group.dart';
import 'profile/parental_control_service.dart';
import 'profile/player_profile.dart';
import 'profile/profile_repository.dart';
import 'progress/player_level.dart';
import 'resources/recursos.dart';
import 'settings/app_preferences.dart';
import 'mascot/reacciones.dart';

/// En qué punto está el jugador. Decide qué pantalla se muestra.
enum AppStage {
  /// Cargando configuración o datos del jugador.
  loading,

  /// Sin sesión: bienvenida, crear cuenta o iniciar sesión.
  signedOut,

  /// Con sesión pero sin perfil u ovejita: pasos de creación.
  onboarding,

  /// Todo listo: pantalla principal.
  ready,

  /// Sin conexión y sin lo necesario en el teléfono (primera vez): aviso
  /// para conectarse y descargar los recursos.
  sinConexion,
}

/// Lo que llegó al reconectarse: premios de las partidas jugadas sin
/// conexión.
/// Qué dejó leer un capítulo: nada, una Lámpara, o una Lámpara que llega
/// al reconectarse (se leyó sin conexión).
enum PremioLectura { ninguno, lampara, pendiente }

/// Una lectura (capítulo) o historia empezada para ganar una Lámpara. Sin
/// conexión no hay [id]: se mide el tiempo en el teléfono y el premio llega
/// al reconectarse.
class LecturaEnCurso {
  const LecturaEnCurso({
    required this.tipo,
    required this.ref,
    required this.id,
    required this.segundos,
    required this.empezo,
  });

  /// 'capitulo' ('GEN:12') o 'historia' ('eden|La creación').
  final String tipo;
  final String ref;
  final int? id;
  final int segundos;
  final DateTime empezo;
}

class PremiosRecibidos {
  const PremiosRecibidos({
    required this.partidas,
    required this.steps,
    required this.espigas,
    required this.talentos,
    required this.lamps,
  });

  /// Partidas que valieron.
  final int partidas;
  final int steps;
  final int espigas;
  final int talentos;
  final int lamps;
}

/// Estado central de la app: configuración remota, sesión, perfil y mascota.
/// Las pantallas lo escuchan y se redibujan cuando cambia.
class AppState extends ChangeNotifier {
  AppState({
    required SupabaseClient client,
    required this.config,
    AppPreferences? preferences,
    CharacterRepository characterRepository = const CharacterRepository(),
  }) : _client = client,
       preferences = preferences ?? AppPreferences.memory(),
       auth = AuthService(client),
       parental = ParentalControlService(client),
       _profiles = ProfileRepository(client),
       _mascots = MascotRepository(client),
       _characters = characterRepository {
    // Las historias vistas se guardan en el servidor, en la partida actual.
    StoryCatalog.alVer = _historiaVista;
  }

  final SupabaseClient _client;

  /// Cliente de Supabase, para los minijuegos que hablan con el servidor.
  SupabaseClient get client => _client;

  final AuthService auth;

  /// Notificaciones, sonidos, música y vibración (guardado en el teléfono).
  final AppPreferences preferences;

  /// PIN de adulto (protege el cambio de rango de edad).
  final ParentalControlService parental;
  final RemoteConfig config;
  final ProfileRepository _profiles;
  final MascotRepository _mascots;
  final CharacterRepository _characters;

  StreamSubscription<AuthState>? _authSubscription;

  AppStage _stage = AppStage.loading;
  AppStage get stage => _stage;

  PlayerProfile? _profile;
  PlayerProfile? get profile => _profile;

  Mascot? _mascot;
  Mascot? get mascot => _mascot;

  CharacterDefinition? _mainCharacter;

  /// Personaje principal elegido desde el servidor (hoy, la ovejita).
  CharacterDefinition? get mainCharacter => _mainCharacter;

  String? _error;
  String? get error => _error;

  // ---------------------------------------------------------------------
  // Sin conexión: se entra con la última copia guardada y las partidas se
  // anotan para mandarlas al volver internet. El servidor decide premios.
  // ---------------------------------------------------------------------

  bool _offline = false;

  /// No hay conexión con el servidor ahora.
  bool get offline => _offline;

  int _pending = 0;

  /// Partidas jugadas sin conexión que todavía no se mandaron.
  int get pendingCount => _pending;

  /// Premios que llegaron al reconectarse (la pantalla de inicio los muestra
  /// y lo pone en null).
  final premiosRecibidos = ValueNotifier<PremiosRecibidos?>(null);

  Timer? _reconnect;
  AppLifecycleListener? _lifecycle;

  // ---------------------------------------------------------------------
  // En línea: mientras el juego está abierto, con sesión y con conexión,
  // avisa al servidor cada 90 segundos que el jugador está aquí. El
  // servidor lo da por conectado si el último aviso tiene menos de 3
  // minutos (ver `ping_presence` y `list_players`).
  // ---------------------------------------------------------------------

  static const _cadaLatido = Duration(seconds: 90);

  Timer? _latido;
  bool _enPrimerPlano = true;

  /// Enciende o apaga el latido según el estado actual.
  void _ajustarLatido() {
    final debeLatir =
        _stage == AppStage.ready &&
        !_offline &&
        _enPrimerPlano &&
        auth.currentUser != null;
    if (!debeLatir) {
      _latido?.cancel();
      _latido = null;
      return;
    }
    if (_latido != null) return;
    unawaited(_latir());
    _latido = Timer.periodic(_cadaLatido, (_) => unawaited(_latir()));
  }

  /// Un latido. Si falla se comprueba la conexión: sin internet la app pasa
  /// a modo sin conexión y el latido se apaga solo.
  Future<void> _latir() async {
    try {
      await _client.rpc<dynamic>('ping_presence');
    } catch (_) {
      await checkConnection();
    }
  }

  /// Partidas empezadas: cuándo (para anotarlas si se corta internet).
  final _playStarted = <int, DateTime>{};
  final _playKind = <int, String>{};
  int _localPlayIds = 0;

  void _goOffline() {
    if (!_offline) {
      _offline = true;
      notifyListeners();
    }
    _reconnect ??= Timer.periodic(
      const Duration(seconds: 40),
      (_) => unawaited(checkConnection()),
    );
    _ajustarLatido();
  }

  /// Prueba la conexión; si volvió, manda lo pendiente y actualiza todo.
  Future<void> checkConnection() async {
    try {
      // Consulta mínima y pública: la versión publicada.
      await _client.rpc('get_app_release').timeout(const Duration(seconds: 8));
    } catch (_) {
      _goOffline();
      return;
    }
    _reconnect?.cancel();
    _reconnect = null;
    final wasOffline = _offline || _stage == AppStage.sinConexion;
    _offline = false;
    _ajustarLatido();
    if (_mainCharacter == null) {
      // Primera vez: recién ahora se pueden bajar los recursos.
      _setStage(AppStage.loading);
      await Recursos.instance.actualizar();
      // Personajes, escenas y datos de los juegos, que antes no se pudieron
      // leer, antes de entrar.
      await Future.wait([
        Personajes.load(),
        JuegosDatos.load(),
        Reacciones.load(),
      ]);
      await start();
      return;
    }
    unawaited(Recursos.instance.actualizar());
    if (wasOffline) await _refresh();
    await syncPending();
    await _enviarMarcasPendientes();
    await _enviarHistoriasPendientes();
  }

  Future<void> _countPending() async {
    final user = auth.currentUser;
    _pending = user == null
        ? 0
        : (await PartidasPendientes.load(user.id)).length;
    notifyListeners();
  }

  Future<void> _addPending(PartidaPendiente p) async {
    final user = auth.currentUser;
    if (user == null) return;
    await PartidasPendientes.add(user.id, p);
    await _countPending();
  }

  /// Manda al servidor las partidas jugadas sin conexión.
  Future<void> syncPending() async {
    final user = auth.currentUser;
    if (user == null) return;
    final list = await PartidasPendientes.load(user.id);
    if (list.isEmpty) return;
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc(
          'sync_offline',
          params: {
            'p_events': [for (final p in list) p.toJson()],
            'p_wallet': {'espigas': _espigas, 'talentos': _talentos},
          },
        ) as Map,
      );
      final results = (data['results'] as List? ?? const [])
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
      // Las que el servidor ya recibió (valieran o no) salen de la lista.
      await PartidasPendientes.remove(user.id, {
        for (final r in results) r['id'] as String,
      });
      var partidas = 0, steps = 0, espigas = 0, talentos = 0, lamps = 0;
      for (final r in results) {
        if (r['ok'] != true) continue;
        partidas++;
        final res = Map<String, dynamic>.from(r['result'] as Map? ?? {});
        int n(String k) => (res[k] as num?)?.toInt() ?? 0;
        steps += n('steps_awarded');
        espigas += n('espigas_awarded');
        talentos += n('talentos_awarded');
        lamps += n('lamps_awarded');
      }
      await _countPending();
      await loadWallet();
      if (partidas > 0) {
        premiosRecibidos.value = PremiosRecibidos(
          partidas: partidas,
          steps: steps,
          espigas: espigas,
          talentos: talentos,
          lamps: lamps,
        );
      }
    } catch (_) {
      _goOffline();
    }
  }

  /// Anota una partida que no se pudo cerrar con el servidor. Devuelve la
  /// respuesta para la pantalla: sin premios todavía, con `pending`.
  Future<Map<String, dynamic>> _pendingResult(
    int playId,
    String kind,
    Map<String, dynamic> data,
  ) async {
    final started =
        _playStarted.remove(playId) ??
        DateTime.now().subtract(const Duration(minutes: 1));
    _playKind.remove(playId);
    await _addPending(
      PartidaPendiente(
        id: PartidaPendiente.newId(),
        kind: kind,
        startedAt: started,
        finishedAt: DateTime.now(),
        // Si empezó con conexión, el servidor termina esa misma partida.
        data: {...data, if (playId > 0) 'play_id': playId},
      ),
    );
    _goOffline();
    return {'ok': true, 'pending': true};
  }

  int _steps = 0;
  int _espigas = 0;
  int _talentos = 0;

  /// Pasos: experiencia, solo suben y marcan el nivel.
  int get steps => _steps;

  /// Espigas: alimento de la ovejita.
  int get espigas => _espigas;

  /// Talentos: monedas que se gastan.
  int get talentos => _talentos;

  /// Nivel según los Pasos.
  PlayerLevel get level => PlayerLevel(_steps);

  /// Nombre del nivel actual ("Corderito", "Peregrino"...).
  String get levelName => config.economy.levelName(level.level);

  /// Aplica los totales que devolvió el servidor (`steps`, `espigas`,
  /// `talentos`). Los que no vienen quedan igual. Si con esto subió de
  /// nivel, devuelve el nivel nuevo.
  int? applyTotals(Map<String, dynamic> data) {
    final before = level.level;
    _steps = (data['steps'] as num?)?.toInt() ?? _steps;
    _espigas = (data['espigas'] as num?)?.toInt() ?? _espigas;
    _talentos = (data['talentos'] as num?)?.toInt() ?? _talentos;
    _applyLamps(data);
    notifyListeners();
    final after = level.level;
    return after > before ? after : null;
  }

  /// Guarda los cambios del perfil: nombre del jugador, color del ícono y
  /// nombre de la ovejita.
  Future<void> updateProfile({
    String? displayName,
    String? avatarColor,
    String? mascotName,
  }) async {
    final user = auth.currentUser;
    if (user == null) return;
    if (displayName != null || avatarColor != null) {
      _profile = await _profiles.updateEditable(
        userId: user.id,
        displayName: displayName,
        avatarColor: avatarColor,
      );
    }
    if (mascotName != null && mascotName.trim().isNotEmpty) {
      final updated = await _mascots.updateLook(
        userId: user.id,
        name: mascotName.trim(),
      );
      _mascot = updated;
    }
    notifyListeners();
  }

  /// Cambia el personaje (ovejita u ovejito) y/o los accesorios puestos.
  Future<void> updateMascotLook({
    String? characterId,
    Map<String, String>? accessories,
  }) async {
    final user = auth.currentUser;
    if (user == null) return;
    _mascot = await _mascots.updateLook(
      userId: user.id,
      characterId: characterId,
      equippedAccessories: accessories,
    );
    notifyListeners();
  }

  /// Para capturas y pruebas: carga un jugador sin hablar con el servidor.
  @visibleForTesting
  void debugSeed({required PlayerProfile profile, required Mascot mascot}) {
    _profile = profile;
    _mascot = mascot;
    _stage = AppStage.ready;
    _coverDone = true;
    _slot = profile.ageGroup.saveSlot;
    notifyListeners();
  }

  // ---------------------------------------------------------------------
  // Partida de su grupo (niños o mayores). Todo lo guarda
  // el servidor; aquí solo se muestra.
  // ---------------------------------------------------------------------

  /// Máximo de Lámparas que se recargan solas.
  static const lampsMax = 5;

  /// Cada cuánto se recarga una Lámpara.
  static const lampRefill = Duration(minutes: 30);

  String? _slot;
  final _lamparas = Lamparas(maximo: lampsMax, recarga: lampRefill.inSeconds);
  int _stopsDone = 0;
  int _zonesUnlocked = 1;
  bool _bibleReadToday = false;

  /// Partida actual: `ninos` (3 a 11) o `adultos` (desde 12).
  String? get slot => _slot;

  /// Lámparas disponibles, contando las que se recargaron desde la última
  /// respuesta del servidor (el servidor hace la misma cuenta).
  /// La recarga usa un reloj que no cambia con la hora del teléfono.
  int get lamps => _lamparas.cantidad;

  /// Tiempo hasta la próxima Lámpara, o null si están llenas.
  Duration? get nextLampIn {
    final s = _lamparas.proxima;
    return s == null ? null : Duration(seconds: s);
  }

  /// Paradas del mapa completadas, en orden.
  int get stopsDone => _stopsDone;

  /// Zonas del mapa abiertas (la primera siempre lo está).
  int get zonesUnlocked => _zonesUnlocked;

  /// Si ya leyó hoy un capítulo de la Biblia (da una Lámpara por día).
  bool get bibleReadToday => _bibleReadToday;

  void _applyLamps(Map<String, dynamic> data) {
    final l = (data['lamps'] as num?)?.toInt();
    if (l == null) return;
    _lamparas.delServidor(l, (data['next_lamp_in'] as num?)?.toInt());
    _guardarLamparas();
  }

  /// Las Lámparas quedan guardadas en el teléfono: cerrar y abrir el juego
  /// sin conexión no las vuelve a llenar.
  void _guardarLamparas() {
    final user = auth.currentUser;
    if (user == null) return;
    unawaited(SesionGuardada.merge(user.id, {'lamparas': _lamparas.guardar()}));
  }

  /// Lee del servidor todo lo de la partida actual.
  Future<void> loadWallet() async {
    if (auth.currentUser == null) return;
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc('get_my_save').timeout(const Duration(seconds: 10))
            as Map,
      );
      if (_slot != null && _slot != data['slot']) {
        _mapStars = const {};
      }
      _applySave(data);
      unawaited(SesionGuardada.merge(auth.currentUser!.id, {'save': data}));
    } catch (_) {
      _goOffline();
      return;
    }
    await claimAccessories();
    _bibleReadToday = await bibleReadsLeft() <= 0;
    await loadMinigames();
  }

  void _applySave(Map<String, dynamic> data) {
    _slot = data['slot'] as String?;
    _bibleReadToday = data['bible_read_today'] == true;
    final map = data['map'];
    if (map is Map) _applyMap(Map<String, dynamic>.from(map));
    applyTotals(data);
  }

  Map<String, int> _ownedAccessories = const {};

  /// Accesorios que tiene el jugador (id → cantidad).
  Map<String, int> get ownedAccessories => _ownedAccessories;

  /// Pide al servidor lo libre y los premios de zonas completadas. Devuelve
  /// los accesorios nuevos que se ganaron ahora.
  Future<List<String>> claimAccessories() async {
    if (auth.currentUser == null) return const [];
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc('claim_accessories') as Map,
      );
      final items = Map<String, dynamic>.from(data['items'] as Map? ?? {});
      _applyAccessories(items);
      unawaited(
        SesionGuardada.merge(auth.currentUser!.id, {'accesorios': items}),
      );
      return [for (final x in data['new'] as List? ?? const []) x as String];
    } catch (_) {
      return const [];
    }
  }

  void _applyAccessories(Map<String, dynamic> items) {
    _ownedAccessories = {
      for (final e in items.entries) e.key: (e.value as num).toInt(),
    };
    notifyListeners();
  }

  Map<int, int> _mapStars = const {};

  /// Estrellas ganadas en cada parada del mapa (índice → 1 a 3).
  Map<int, int> get mapStars => _mapStars;

  /// Paradas que cuentan para el álbum: el mayor avance del mapa en
  /// cualquiera de las partidas. Así los personajes y las historias
  /// descubiertas no se pierden al pasar de niños a mayores o al revés.
  int get albumStops {
    final guardadas = preferences.albumStops;
    return guardadas > _stopsDone ? guardadas : _stopsDone;
  }

  /// Pide al servidor el mayor avance de todas las partidas (sin conexión
  /// queda el último guardado).
  Future<void> loadAlbumStops() async {
    if (offline || auth.currentUser == null) return;
    try {
      final n = await _client.rpc<dynamic>('album_paradas');
      if (n is num && n.toInt() != preferences.albumStops) {
        await preferences.setAlbumStops(n.toInt());
        notifyListeners();
      }
    } catch (_) {
      // Sin respuesta: el álbum usa lo último guardado.
    }
  }

  /// Vuelve a leer la partida (avance del mapa incluido).
  Future<void> loadMapProgress() => loadWallet();

  void _applyMap(Map<String, dynamic> row) {
    final done = (row['stops_done'] as num?)?.toInt();
    if (done != null) {
      _stopsDone = done;
      preferences.setMapStopsDone(done);
    }
    final zones = (row['zones_unlocked'] as num?)?.toInt();
    if (zones != null) _zonesUnlocked = zones;
    final stars = row['stars'];
    if (stars is Map) {
      _mapStars = {
        for (final e in stars.entries)
          int.parse(e.key.toString()): (e.value as num).toInt(),
      };
    }
    notifyListeners();
  }

  /// Si el último intento de jugar falló por falta de Lámparas.
  bool lastPlayNoLamps = false;

  /// Empieza una partida: gasta una Lámpara. Devuelve el número de partida
  /// o un mensaje para mostrar si no se pudo.
  Future<({int? playId, String? error})> startPlay(String kind) async {
    try {
      final data = Map<String, dynamic>.from(
        await _client
                .rpc('start_play', params: {'p_kind': kind})
                .timeout(const Duration(seconds: 10))
            as Map,
      );
      _applyLamps(data);
      notifyListeners();
      if (data['ok'] == true) {
        final id = (data['play_id'] as num).toInt();
        _playStarted[id] = DateTime.now();
        _playKind[id] = kind;
        return (playId: id, error: null);
      }
      lastPlayNoLamps = data['reason'] == 'no_lamps';
      if (lastPlayNoLamps) {
        final wait = nextLampIn;
        final minutes = wait == null ? 0 : (wait.inSeconds / 60).ceil();
        return (
          playId: null,
          error:
              'Te quedaste sin Lámparas. La próxima se enciende en $minutes min. '
              'También ganas una leyendo un capítulo de la Biblia.',
        );
      }
      return (playId: null, error: 'No se pudo empezar. Intenta de nuevo.');
    } catch (_) {
      return _startOffline(kind);
    }
  }

  /// Sin conexión se puede jugar paradas y minijuegos con las Lámparas que
  /// ya se tienen (el servidor las vuelve a contar al recibir la partida).
  ({int? playId, String? error}) _startOffline(String kind) {
    _goOffline();
    if (kind != 'parada' && kind != 'minijuego') {
      return (playId: null, error: 'Para esto necesitas conexión a internet.');
    }
    if (lamps < 1) {
      lastPlayNoLamps = true;
      final wait = nextLampIn;
      final minutes = wait == null ? 0 : (wait.inSeconds / 60).ceil();
      return (
        playId: null,
        error:
            'Te quedaste sin Lámparas. La próxima se enciende en $minutes min.',
      );
    }
    _lamparas.gastar();
    _guardarLamparas();
    final id = -(++_localPlayIds);
    _playStarted[id] = DateTime.now();
    _playKind[id] = kind;
    notifyListeners();
    return (playId: id, error: null);
  }

  /// Avisa al servidor que se terminó una parada. Devuelve la respuesta (con
  /// premios y totales) o null si no se pudo.
  Future<Map<String, dynamic>?> completeStop(
    int playId,
    int index,
    int stars,
  ) async {
    if (playId < 0) return _completeStopOffline(playId, index, stars);
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc(
          'complete_stop',
          params: {
            'play_id': playId,
            'stop_index': index,
            'earned_stars': stars,
          },
        ) as Map,
      );
      if (data['ok'] != true) return null;
      _applyMap(data);
      applyTotals(data);
      _playStarted.remove(playId);
      final won = await claimAccessories();
      if (won.isNotEmpty) data['accessories_won'] = won;
      return data;
    } catch (_) {
      return _completeStopOffline(playId, index, stars);
    }
  }

  /// Parada terminada sin conexión: se anota y se adelanta el mapa en el
  /// teléfono para poder seguir jugando (el servidor lo confirma después).
  Future<Map<String, dynamic>> _completeStopOffline(
    int playId,
    int index,
    int stars,
  ) async {
    final firstTime = index == _stopsDone && stars >= 1;
    if (firstTime) _stopsDone++;
    if (stars > (_mapStars[index] ?? 0)) {
      _mapStars = {..._mapStars, index: stars};
    }
    final data = await _pendingResult(playId, 'parada', {
      'stop_index': index,
      'stars': stars,
    });
    notifyListeners();
    return {...data, 'first_time': firstTime};
  }

  /// Abre la zona siguiente del mapa pagando Talentos. Devuelve un mensaje
  /// si no se pudo.
  Future<String?> unlockZone() async {
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc('unlock_zone') as Map,
      );
      if (data['ok'] == true) {
        _zonesUnlocked = (data['zones_unlocked'] as num).toInt();
        applyTotals(data);
        return null;
      }
      return switch (data['reason']) {
        'no_talentos' =>
          'Necesitas ${data['cost']} ${config.economy.coins}. '
              'Gánalos completando paradas y misiones.',
        'zone_not_done' => 'Primero termina todas las paradas de esta zona.',
        _ => 'No se pudo abrir la zona.',
      };
    } catch (_) {
      return 'No hay conexión. Intenta de nuevo.';
    }
  }

  /// Termina un minijuego del inicio (memoria, rompecabezas).
  Future<Map<String, dynamic>?> finishMinigame(int playId, int stars) async {
    if (playId < 0) {
      return _pendingResult(playId, 'minijuego', {
        'game': 'clasico',
        'level': 1,
        'stars': stars,
      });
    }
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc(
          'finish_minigame',
          params: {'play_id': playId, 'earned_stars': stars},
        ) as Map,
      );
      if (data['ok'] != true) return null;
      _playStarted.remove(playId);
      applyTotals(data);
      return data;
    } catch (_) {
      return _pendingResult(playId, 'minijuego', {
        'game': 'clasico',
        'level': 1,
        'stars': stars,
      });
    }
  }

  Map<String, dynamic> _minigames = const {};
  Map<String, dynamic> _shop = const {};

  /// Precios de la tienda de mejoras: juego → mejora → lista de precios.
  Map<String, dynamic> get minigameShop => _shop;

  /// Nivel guardado de un minijuego (empieza en 1).
  int minigameLevel(String game) =>
      ((_minigames[game] as Map?)?['level'] as num?)?.toInt() ?? 1;

  /// Mejoras compradas de un minijuego (mejora → escalón).
  Map<String, int> minigameUpgrades(String game) {
    final u = (_minigames[game] as Map?)?['upgrades'] as Map?;
    return {
      for (final e in (u ?? const {}).entries)
        e.key as String: (e.value as num).toInt(),
    };
  }

  Future<void> loadMinigames() async {
    if (auth.currentUser == null) return;
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc('get_minigames') as Map,
      );
      _applyMinigames(data);
      unawaited(
        SesionGuardada.merge(auth.currentUser!.id, {'minijuegos': data}),
      );
    } catch (_) {}
  }

  void _applyMinigames(Map<String, dynamic> data) {
    _minigames = Map<String, dynamic>.from(data['progress'] as Map? ?? {});
    _shop = Map<String, dynamic>.from(data['shop'] as Map? ?? {});
    notifyListeners();
  }

  /// Compra el siguiente escalón de una mejora. Devuelve un mensaje si no se pudo.
  Future<String?> buyUpgrade(String game, String kind) async {
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc(
          'buy_upgrade',
          params: {'p_game': game, 'p_kind': kind},
        ) as Map,
      );
      if (data['ok'] != true) {
        return switch (data['reason']) {
          'no_talentos' => 'Te faltan Talentos (cuesta ${data['price']}).',
          'max' => 'Ya está al máximo.',
          _ => 'No se pudo comprar.',
        };
      }
      applyTotals(data);
      await loadMinigames();
      return null;
    } catch (_) {
      return 'No hay conexión.';
    }
  }

  /// Termina un minijuego con nivel alcanzado y lo juntado (el servidor
  /// pone los topes).
  Future<Map<String, dynamic>?> finishMinigame2(
    int playId,
    int stars, {
    required String game,
    required int level,
    int espigas = 0,
    int talentos = 0,
    int lamps = 0,
  }) async {
    final pendiente = {
      'game': game,
      'level': level,
      'stars': stars,
      'espigas': espigas,
      'talentos': talentos,
      'lamps': lamps,
    };
    if (playId < 0) return _minigameOffline(playId, game, level, pendiente);
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc(
          'finish_minigame2',
          params: {
            'play_id': playId,
            'earned_stars': stars,
            'p_game': game,
            'p_level': level,
            'p_espigas': espigas,
            'p_talentos': talentos,
            'p_lamps': lamps,
          },
        ) as Map,
      );
      if (data['ok'] != true) return null;
      _playStarted.remove(playId);
      applyTotals(data);
      await loadMinigames();
      return data;
    } catch (_) {
      return _minigameOffline(playId, game, level, pendiente);
    }
  }

  /// Minijuego terminado sin conexión: se anota y el nivel sube en el
  /// teléfono para la próxima partida (el servidor pone los topes después).
  Future<Map<String, dynamic>> _minigameOffline(
    int playId,
    String game,
    int level,
    Map<String, dynamic> pendiente,
  ) async {
    final current = minigameLevel(game);
    if (level > current) {
      _minigames = {
        ..._minigames,
        game: {...?(_minigames[game] as Map?), 'level': level},
      };
    }
    final data = await _pendingResult(playId, 'minijuego', pendiente);
    notifyListeners();
    return {...data, 'level': level};
  }

  /// Lecturas que todavía dan Lámpara hoy.
  Future<int> bibleReadsLeft() async {
    try {
      return ((await _client.rpc('bible_reads_left')) as num).toInt();
    } catch (_) {
      return 0;
    }
  }

  /// Avisa que se leyó un capítulo de la Biblia. La primera vez del día
  /// da una Lámpara. Sin conexión queda anotado ([openedAt] = cuándo empezó
  /// a leer) y la Lámpara llega al reconectarse.
  Future<PremioLectura> readBibleChapter({DateTime? openedAt}) async {
    if (auth.currentUser == null) return PremioLectura.ninguno;
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc('read_bible_chapter') as Map,
      );
      _bibleReadToday = ((data['reads_left'] as num?) ?? 0) <= 0;
      applyTotals(data);
      return (data['lamps_awarded'] as num?) == 1
          ? PremioLectura.lampara
          : PremioLectura.ninguno;
    } catch (_) {
      var premio = PremioLectura.ninguno;
      if (!_bibleReadToday) {
        await _addPending(
          PartidaPendiente(
            id: PartidaPendiente.newId(),
            kind: 'biblia',
            startedAt:
                openedAt ?? DateTime.now().subtract(const Duration(minutes: 1)),
            finishedAt: DateTime.now(),
          ),
        );
        _bibleReadToday = true;
        premio = PremioLectura.pendiente;
      }
      _goOffline();
      return premio;
    }
  }

  // ---------------------------------------------------------------------
  // Lámparas por leer (jóvenes y adultos) o ver historias (niños): hasta
  // las del día que diga el servidor, cada vez una distinta. Los capítulos
  // leídos quedan marcados en la Biblia.
  // ---------------------------------------------------------------------

  Set<String> _capitulosLeidos = {};

  /// Capítulos ya leídos ('GEN:12').
  Set<String> get capitulosLeidos => _capitulosLeidos;

  /// Marcas hechas sin conexión, para mandar al volver.
  final Set<String> _marcasPendientes = {};

  /// Partida actual: niños o mayores (la Biblia y las historias vistas
  /// van por partida).
  String get _partida => _profile?.ageGroup.saveSlot ?? 'ninos';

  /// Trae del servidor los capítulos leídos de esta partida (sin conexión,
  /// los guardados).
  Future<void> cargarCapitulosLeidos() async {
    final user = auth.currentUser;
    if (user == null) return;
    final partida = _partida;
    try {
      final rows = await _client
          .from('bible_chapters_read')
          .select('libro, capitulo')
          .eq('slot', partida)
          .timeout(const Duration(seconds: 10));
      _capitulosLeidos = {
        for (final r in rows) '${r['libro']}:${r['capitulo']}',
        ..._marcasPendientes,
      };
      unawaited(
        SesionGuardada.merge(user.id, {
          'leidos:$partida': _capitulosLeidos.toList(),
        }),
      );
    } on Object catch (error) {
      debugPrint('Biblia: no se pudieron traer los leídos ($error)');
      final guardados = (await SesionGuardada.load(
        user.id,
      ))?['leidos:$partida'];
      _capitulosLeidos = {
        if (guardados is List) ...guardados.cast<String>(),
        ..._marcasPendientes,
      };
    }
    notifyListeners();
  }

  void _marcarLeido(String ref) {
    if (!_capitulosLeidos.add(ref)) return;
    final user = auth.currentUser;
    if (user != null) {
      unawaited(
        SesionGuardada.merge(user.id, {
          'leidos:$_partida': _capitulosLeidos.toList(),
        }),
      );
    }
    notifyListeners();
  }

  /// Historias vistas sin conexión, para mandar al volver.
  final Set<String> _historiasPendientes = {};

  /// Trae del servidor las historias vistas de esta partida (el álbum y qué
  /// historia sale después). Las que el teléfono tenía guardadas de antes
  /// se suben una vez.
  Future<void> cargarHistoriasVistas() async {
    final user = auth.currentUser;
    if (user == null) return;
    final partida = _partida;
    final viejas = await StoryCatalog.tomarVistasViejas();
    _historiasPendientes.addAll(viejas);
    await _enviarHistoriasPendientes();
    Set<String> vistas;
    try {
      final rows = await _client
          .from('historias_vistas')
          .select('ref')
          .eq('slot', partida)
          .timeout(const Duration(seconds: 10));
      vistas = {for (final r in rows) r['ref'] as String};
      unawaited(
        SesionGuardada.merge(user.id, {'historias:$partida': vistas.toList()}),
      );
    } on Object catch (error) {
      debugPrint('Historias: no se pudieron traer las vistas ($error)');
      final guardadas = (await SesionGuardada.load(
        user.id,
      ))?['historias:$partida'];
      vistas = {if (guardadas is List) ...guardadas.cast<String>()};
    }
    StoryCatalog.ponerVistas({...vistas, ..._historiasPendientes});
    notifyListeners();
  }

  void _historiaVista(String ref) {
    _historiasPendientes.add(ref);
    final user = auth.currentUser;
    if (user != null) {
      unawaited(
        SesionGuardada.merge(user.id, {
          'historias:$_partida': [...StoryCatalog.vistas],
        }),
      );
    }
    unawaited(_enviarHistoriasPendientes());
  }

  Future<void> _enviarHistoriasPendientes() async {
    if (_historiasPendientes.isEmpty || auth.currentUser == null) return;
    final refs = _historiasPendientes.toList();
    try {
      await _client.rpc('historias_marcar', params: {'p_refs': refs});
      _historiasPendientes.removeAll(refs);
    } on Object catch (error) {
      debugPrint('Historias: vistas pendientes sin enviar ($error)');
    }
  }

  Future<void> _enviarMarcasPendientes() async {
    for (final ref in _marcasPendientes.toList()) {
      final p = ref.split(':');
      try {
        await _client.rpc(
          'marcar_capitulo_leido',
          params: {'p_libro': p.first, 'p_capitulo': int.parse(p.last)},
        );
        _marcasPendientes.remove(ref);
      } on Object catch (error) {
        debugPrint('Biblia: marca pendiente sin enviar ($error)');
        return;
      }
    }
  }

  /// Antes de cerrar sesión: intenta mandar lo jugado o leído sin conexión.
  /// Devuelve cuántas cosas quedaron sin enviar (0 si se mandó todo).
  Future<int> enviarAntesDeSalir() async {
    final user = auth.currentUser;
    if (user == null) return 0;
    await syncPending();
    await _enviarMarcasPendientes();
    await _enviarHistoriasPendientes();
    final partidas = await PartidasPendientes.load(user.id);
    return partidas.length +
        _marcasPendientes.length +
        _historiasPendientes.length;
  }

  /// Cierra la sesión y deja el teléfono limpio: borra lo de esta cuenta
  /// (copia sin conexión y partidas sin enviar) y los ajustes vuelven a
  /// como vienen. Los dibujos y sonidos del juego quedan (son de todos).
  Future<void> cerrarSesion() async {
    final user = auth.currentUser;
    await auth.signOut();
    await _limpiarTelefono(user?.id);
  }

  /// Borra la cuenta en el servidor y lo suyo del teléfono.
  Future<void> borrarCuenta() async {
    final user = auth.currentUser;
    await auth.deleteAccount();
    await _limpiarTelefono(user?.id);
  }

  Future<void> _limpiarTelefono(String? userId) async {
    _marcasPendientes.clear();
    _historiasPendientes.clear();
    StoryCatalog.ponerVistas(const {});
    if (userId != null) {
      await PartidasPendientes.borrar(userId);
      await SesionGuardada.borrar(userId);
    }
    await preferences.reiniciar();
  }

  /// Empieza a leer un capítulo ('capitulo', 'GEN:12') o a ver una historia
  /// ('historia', 'eden|La creación'). El servidor mide el tiempo.
  Future<LecturaEnCurso> empezarLectura(String tipo, String ref) async {
    final ahora = DateTime.now();
    try {
      final data = Map<String, dynamic>.from(
        await _client
                .rpc('empezar_lectura', params: {'p_tipo': tipo, 'p_ref': ref})
                .timeout(const Duration(seconds: 8))
            as Map,
      );
      if (data['ok'] == true) {
        return LecturaEnCurso(
          tipo: tipo,
          ref: ref,
          id: (data['id'] as num).toInt(),
          segundos: (data['segundos'] as num?)?.toInt() ?? 25,
          empezo: ahora,
        );
      }
    } on Object catch (error) {
      debugPrint('Lectura: sin servidor, se mide en el teléfono ($error)');
      _goOffline();
    }
    return LecturaEnCurso(
      tipo: tipo,
      ref: ref,
      id: null,
      segundos: tipo == 'capitulo' ? 25 : 20,
      empezo: ahora,
    );
  }

  /// Termina la lectura: queda marcada y, si corresponde, da la Lámpara
  /// (sin conexión, queda anotada y llega al reconectarse).
  Future<PremioLectura> terminarLectura(LecturaEnCurso l) async {
    if (l.tipo == 'capitulo') _marcarLeido(l.ref);
    final id = l.id;
    if (id != null) {
      try {
        final data = Map<String, dynamic>.from(
          await _client.rpc('terminar_lectura', params: {'p_id': id}) as Map,
        );
        if (data['ok'] == true) {
          _bibleReadToday = ((data['quedan'] as num?) ?? 0) <= 0;
          applyTotals(data);
          return (data['lamps_awarded'] as num?) == 1
              ? PremioLectura.lampara
              : PremioLectura.ninguno;
        }
        return PremioLectura.ninguno;
      } on Object catch (error) {
        debugPrint('Lectura: se termina sin conexión ($error)');
      }
    }
    if (l.tipo == 'capitulo') _marcasPendientes.add(l.ref);
    return readBibleChapter(openedAt: l.empezo);
  }

  /// Al empezar una partida: ¿aparece una lamparita? Lo decide el servidor
  /// (sin conexión, no).
  Future<bool> sortearLampara(int playId) async {
    if (playId < 0) return false;
    try {
      final data = Map<String, dynamic>.from(
        await _client
                .rpc('sortear_lampara', params: {'p_play_id': playId})
                .timeout(const Duration(seconds: 6))
            as Map,
      );
      return data['lampara'] == true;
    } on Object catch (error) {
      debugPrint('Lamparita: sin sorteo ($error)');
      return false;
    }
  }

  /// Le da una espiga a la ovejita. Devuelve un mensaje si no se pudo.
  Future<String?> feedMascot() async {
    final current = _mascot;
    if (current == null) return null;
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc('feed_mascot') as Map,
      );
      if (data['espigas'] != null) applyTotals({'espigas': data['espigas']});
      if (data['ok'] == true) {
        _mascot = current.copyWith(
          hunger: (data['hunger'] as num).toInt(),
          lastFedAt: DateTime.now(),
        );
        notifyListeners();
        return null;
      }
      return switch (data['reason']) {
        'no_food' =>
          'Una comida cuesta ${data['cost'] ?? config.hunger.mealCost} '
              '${config.economy.food}. Gánalas jugando y con las misiones.',
        'full' => 'La panza de ${current.name} ya está llena.',
        _ => 'No se pudo dar de comer. Intenta de nuevo.',
      };
    } catch (_) {
      return 'No hay conexión. Intenta de nuevo.';
    }
  }

  bool _coverDone = false;

  /// La portada (con JUGAR) se muestra al abrir la app hasta que se toca JUGAR.
  bool get coverDone => _coverDone;

  void leaveCover() {
    _coverDone = true;
    notifyListeners();
  }

  void backToCover() {
    _coverDone = false;
    notifyListeners();
  }

  /// Rango de edad activo. Antes de tener perfil se usa el infantil, que es
  /// el más amigable para la bienvenida.
  AgeGroup get ageGroup {
    final p = _profile;
    if (p != null) return p.ageGroup;
    final saved = preferences.lastAgeGroup;
    return saved == null ? AgeGroup.kids7to11 : AgeGroup.fromDb(saved);
  }

  /// Cada cambio guarda la edad del jugador en el teléfono, para abrir la
  /// próxima vez directo con su estilo.
  @override
  void notifyListeners() {
    final p = _profile;
    if (p != null && preferences.lastAgeGroup != p.ageGroup.dbValue) {
      preferences.setLastAgeGroup(p.ageGroup.dbValue);
    }
    super.notifyListeners();
  }

  Future<void> start() async {
    _lifecycle ??= AppLifecycleListener(
      onResume: () {
        _enPrimerPlano = true;
        _ajustarLatido();
        unawaited(checkConnection());
      },
      onPause: () {
        _enPrimerPlano = false;
        _ajustarLatido();
      },
    );
    try {
      _mainCharacter = await _characters.load(config.mainCharacterId);
    } catch (_) {
      // Sin conexión y sin los recursos descargados (primera vez).
      _setStage(AppStage.sinConexion);
      _goOffline();
      return;
    }
    _authSubscription = auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.signedIn ||
          state.event == AuthChangeEvent.signedOut ||
          state.event == AuthChangeEvent.initialSession) {
        _refresh();
      }
    });
    await _refresh();
  }

  Future<void> _refresh() async {
    final user = auth.currentUser;
    if (user == null) {
      _profile = null;
      _mascot = null;
      _setStage(AppStage.signedOut);
      return;
    }
    // Errores que quedaron anotados (incluso antes de entrar): se mandan.
    unawaited(Errores.enviar());

    try {
      _profile = await _profiles.fetch(user.id);
      _mascot = await _mascots.fetch(user.id);
      _error = null;
      _offline = false;
      unawaited(
        SesionGuardada.merge(user.id, {
          'perfil': _profile?.toRow(),
          'ovejita': _mascot?.toCacheRow(),
        }),
      );
      _setStage(
        _profile != null && _mascot != null
            ? AppStage.ready
            : AppStage.onboarding,
      );
      unawaited(loadWallet());
      unawaited(cargarCapitulosLeidos());
      unawaited(cargarHistoriasVistas());
      unawaited(_countPending().then((_) => syncPending()));
    } catch (_) {
      await _enterOffline(user.id);
    }
  }

  /// Sin conexión: entra con la última copia guardada. Si nunca se guardó
  /// nada (primera vez), muestra el aviso para conectarse.
  Future<void> _enterOffline(String userId) async {
    _goOffline();
    final saved = await SesionGuardada.load(userId);
    final perfil = saved?['perfil'];
    final ovejita = saved?['ovejita'];
    if (perfil is! Map || ovejita is! Map) {
      _setStage(AppStage.sinConexion);
      return;
    }
    _profile = PlayerProfile.fromRow(Map<String, dynamic>.from(perfil));
    _mascot = Mascot.fromRow(Map<String, dynamic>.from(ovejita));
    final save = saved?['save'];
    if (save is Map) _applySave(Map<String, dynamic>.from(save));
    // Después del último dato del servidor: lo gastado sin conexión.
    _lamparas.restaurar(saved?['lamparas']);
    final acc = saved?['accesorios'];
    if (acc is Map) _applyAccessories(Map<String, dynamic>.from(acc));
    final leidos = saved?['leidos:$_partida'];
    if (leidos is List) _capitulosLeidos = leidos.cast<String>().toSet();
    final historias = saved?['historias:$_partida'];
    if (historias is List) {
      StoryCatalog.ponerVistas(historias.cast<String>().toSet());
    }
    final mg = saved?['minijuegos'];
    if (mg is Map) _applyMinigames(Map<String, dynamic>.from(mg));
    await _countPending();
    _setStage(AppStage.ready);
  }

  /// Desde el aviso de sin conexión: vuelve a intentar.
  Future<void> retryConnection() => checkConnection();

  /// Guarda el perfil, crea la mascota y, si se eligió, el PIN de adulto al
  /// terminar los pasos de creación.
  Future<void> completeOnboarding({
    required AgeGroup ageGroup,
    required String mascotName,
    required String characterId,
    String avatarColor = 'celeste',
    String? parentalPin,
    Map<String, String> accessories = const {},
  }) async {
    final user = auth.currentUser;
    if (user == null) return;

    final existing = await _profiles.fetch(user.id);
    if (existing == null) {
      _profile = await _profiles.create(
        PlayerProfile(
          userId: user.id,
          ageGroup: ageGroup,
          avatarColor: avatarColor,
        ),
      );
    } else if (existing.ageGroup != ageGroup) {
      // Un perfil a medio crear: se corrige por la función del servidor.
      await parental.changeAgeGroup(ageGroup);
      _profile = await _profiles.fetch(user.id);
    } else {
      _profile = existing;
    }

    _mascot =
        await _mascots.fetch(user.id) ??
        await _mascots.create(
          Mascot(
            userId: user.id,
            characterId: characterId,
            name: mascotName.trim(),
            equippedAccessories: accessories,
          ),
        );

    if (parentalPin != null && !await parental.hasPin()) {
      await parental.createPin(parentalPin);
    }
    _setStage(AppStage.ready);
  }

  /// Vuelve a leer el perfil (por ejemplo, después de cambiar el rango de
  /// edad). La app cambia de estilo si pasó de niño a grande o al revés.
  Future<void> reloadProfile() async {
    final user = auth.currentUser;
    if (user == null) return;
    _profile = await _profiles.fetch(user.id);
    notifyListeners();
    // Niños y mayores tienen cada uno su partida (con su Biblia e historias).
    await loadWallet();
    await cargarCapitulosLeidos();
    await cargarHistoriasVistas();
  }

  void _setStage(AppStage stage) {
    _stage = stage;
    notifyListeners();
    _ajustarLatido();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _reconnect?.cancel();
    _latido?.cancel();
    _lifecycle?.dispose();
    premiosRecibidos.dispose();
    super.dispose();
  }
}
