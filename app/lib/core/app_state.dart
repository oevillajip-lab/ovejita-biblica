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
    notifyListeners();
  }

  /// Lee del servidor los Pasos, Espigas y Talentos del jugador.
  Future<void> loadWallet() async {
    final user = auth.currentUser;
    if (user == null) return;
    try {
      unawaited(loadMapProgress());
      final results = await Future.wait([
        _client
            .from('wallets')
            .select('espigas, talentos')
            .eq('user_id', user.id)
            .maybeSingle(),
        _client
            .from('player_progress')
            .select('steps')
            .eq('user_id', user.id)
            .maybeSingle(),
      ]);
      applyTotals({...?results[0], ...?results[1]});
    } catch (_) {}
  }

  Map<int, int> _mapStars = const {};

  /// Estrellas ganadas en cada parada del mapa (índice → 1 a 3).
  Map<int, int> get mapStars => _mapStars;

  /// Lee del servidor el avance del mapa. El número de paradas hechas se
  /// guarda también en el teléfono para mostrarlo sin conexión.
  Future<void> loadMapProgress() async {
    final user = auth.currentUser;
    if (user == null) return;
    try {
      final row = await _client
          .from('map_progress')
          .select('stops_done, stars')
          .eq('user_id', user.id)
          .maybeSingle();
      if (row == null) return;
      _applyMap(row);
    } catch (_) {}
  }

  void _applyMap(Map<String, dynamic> row) {
    final done = (row['stops_done'] as num?)?.toInt();
    if (done != null) preferences.setMapStopsDone(done);
    final stars = row['stars'];
    if (stars is Map) {
      _mapStars = {
        for (final e in stars.entries)
          int.parse(e.key.toString()): (e.value as num).toInt(),
      };
    }
    notifyListeners();
  }

  /// Avisa al servidor que se terminó una parada. Devuelve la respuesta (con
  /// premios y totales) o null si no se pudo.
  Future<Map<String, dynamic>?> completeStop(int index, int stars) async {
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc(
          'complete_stop',
          params: {'stop_index': index, 'earned_stars': stars},
        ) as Map,
      );
      if (data['ok'] != true) return null;
      _applyMap(data);
      applyTotals(data);
      return data;
    } catch (_) {
      return null;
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
