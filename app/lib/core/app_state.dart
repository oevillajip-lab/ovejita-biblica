import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth/auth_service.dart';
import 'characters/character_definition.dart';
import 'characters/character_repository.dart';
import 'config/remote_config.dart';
import 'mascot/mascot.dart';
import 'mascot/mascot_repository.dart';
import 'profile/age_group.dart';
import 'profile/parental_control_service.dart';
import 'profile/player_profile.dart';
import 'profile/profile_repository.dart';
import 'progress/player_level.dart';
import 'settings/app_preferences.dart';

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
       _characters = characterRepository;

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
  // Partida de su grupo de edad (niños, jóvenes o adultos). Todo lo guarda
  // el servidor; aquí solo se muestra.
  // ---------------------------------------------------------------------

  /// Máximo de Lámparas que se recargan solas.
  static const lampsMax = 5;

  /// Cada cuánto se recarga una Lámpara.
  static const lampRefill = Duration(minutes: 30);

  String? _slot;
  int _lampsBase = lampsMax;
  DateTime _lampsSince = DateTime.now();
  int _stopsDone = 0;
  int _zonesUnlocked = 1;
  bool _bibleReadToday = false;

  /// Partida actual: `ninos`, `jovenes` o `adultos`.
  String? get slot => _slot;

  /// Lámparas disponibles, contando las que se recargaron desde la última
  /// respuesta del servidor (el servidor hace la misma cuenta).
  int get lamps {
    if (_lampsBase >= lampsMax) return _lampsBase;
    final gained =
        DateTime.now().difference(_lampsSince).inSeconds ~/
        lampRefill.inSeconds;
    return (_lampsBase + gained).clamp(0, lampsMax);
  }

  /// Tiempo hasta la próxima Lámpara, o null si están llenas.
  Duration? get nextLampIn {
    if (lamps >= lampsMax) return null;
    final passed =
        DateTime.now().difference(_lampsSince).inSeconds % lampRefill.inSeconds;
    return Duration(seconds: lampRefill.inSeconds - passed);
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
    _lampsBase = l;
    final next = (data['next_lamp_in'] as num?)?.toInt();
    _lampsSince = next == null
        ? DateTime.now()
        : DateTime.now().subtract(
            Duration(seconds: lampRefill.inSeconds - next),
          );
  }

  /// Lee del servidor todo lo de la partida actual.
  Future<void> loadWallet() async {
    if (auth.currentUser == null) return;
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc('get_my_save') as Map,
      );
      if (_slot != null && _slot != data['slot']) {
        _mapStars = const {};
      }
      _slot = data['slot'] as String?;
      _bibleReadToday = data['bible_read_today'] == true;
      final map = data['map'];
      if (map is Map) _applyMap(Map<String, dynamic>.from(map));
      applyTotals(data);
    } catch (_) {}
    await claimAccessories();
    _bibleReadToday = await bibleReadsLeft() <= 0;
    await loadMinigames();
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
      _ownedAccessories = {
        for (final e in items.entries) e.key: (e.value as num).toInt(),
      };
      notifyListeners();
      return [for (final x in data['new'] as List? ?? const []) x as String];
    } catch (_) {
      return const [];
    }
  }

  Map<int, int> _mapStars = const {};

  /// Estrellas ganadas en cada parada del mapa (índice → 1 a 3).
  Map<int, int> get mapStars => _mapStars;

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
        await _client.rpc('start_play', params: {'p_kind': kind}) as Map,
      );
      _applyLamps(data);
      notifyListeners();
      if (data['ok'] == true) {
        return (playId: (data['play_id'] as num).toInt(), error: null);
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
      return (playId: null, error: 'No hay conexión. Intenta de nuevo.');
    }
  }

  /// Avisa al servidor que se terminó una parada. Devuelve la respuesta (con
  /// premios y totales) o null si no se pudo.
  Future<Map<String, dynamic>?> completeStop(
    int playId,
    int index,
    int stars,
  ) async {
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
      final won = await claimAccessories();
      if (won.isNotEmpty) data['accessories_won'] = won;
      return data;
    } catch (_) {
      return null;
    }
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
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc(
          'finish_minigame',
          params: {'play_id': playId, 'earned_stars': stars},
        ) as Map,
      );
      if (data['ok'] != true) return null;
      applyTotals(data);
      return data;
    } catch (_) {
      return null;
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
      _minigames = Map<String, dynamic>.from(data['progress'] as Map? ?? {});
      _shop = Map<String, dynamic>.from(data['shop'] as Map? ?? {});
      notifyListeners();
    } catch (_) {}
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
      applyTotals(data);
      await loadMinigames();
      return data;
    } catch (_) {
      return null;
    }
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
  /// da una Lámpara; devuelve true en ese caso.
  Future<bool> readBibleChapter() async {
    if (auth.currentUser == null) return false;
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc('read_bible_chapter') as Map,
      );
      _bibleReadToday = ((data['reads_left'] as num?) ?? 0) <= 0;
      applyTotals(data);
      return (data['lamps_awarded'] as num?) == 1;
    } catch (_) {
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
          'No tienes ${config.economy.food}. Gánalas con las misiones.',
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
    _mainCharacter = await _characters.load(config.mainCharacterId);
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

    try {
      _profile = await _profiles.fetch(user.id);
      _mascot = await _mascots.fetch(user.id);
      _error = null;
      _setStage(
        _profile != null && _mascot != null
            ? AppStage.ready
            : AppStage.onboarding,
      );
      unawaited(loadWallet());
    } catch (_) {
      _error = 'No pudimos cargar tus datos. Revisa tu conexión.';
      _setStage(AppStage.onboarding);
    }
  }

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
    // Cada grupo de edad tiene su propia partida.
    await loadWallet();
  }

  void _setStage(AppStage stage) {
    _stage = stage;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
