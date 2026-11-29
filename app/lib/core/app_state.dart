import 'progress/player_level.dart';
import 'settings/app_preferences.dart';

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

  int _balance = 0;

  /// Pasos del jugador (los da y descuenta solo el servidor).
  int get balance => _balance;

  int _points = 0;

  /// Puntos de experiencia (solo suben; los da el servidor).
  int get points => _points;

  /// Nivel según los puntos.
  PlayerLevel get level => PlayerLevel(_points);

  /// Actualiza el saldo con el valor que devolvió el servidor.
  void setBalance(int value) {
    _balance = value;
    notifyListeners();
  }

  /// Actualiza los puntos con el valor que devolvió el servidor.
  void setPoints(int value) {
    _points = value;
    notifyListeners();
  }

  /// Lee del servidor los Pasos y los puntos del jugador.
  Future<void> loadBalance() async {
    final user = auth.currentUser;
    if (user == null) return;
    try {
      final results = await Future.wait([
        _client
            .from('wallets')
            .select('balance')
            .eq('user_id', user.id)
            .maybeSingle(),
        _client
            .from('player_points')
            .select('points')
            .eq('user_id', user.id)
            .maybeSingle(),
      ]);
      _balance = (results[0]?['balance'] as num?)?.toInt() ?? 0;
      _points = (results[1]?['points'] as num?)?.toInt() ?? 0;
      notifyListeners();
    } catch (_) {}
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
  AgeGroup get ageGroup => _profile?.ageGroup ?? AgeGroup.kids7to11;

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
      unawaited(loadBalance());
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
    String? parentalPin,
    Map<String, String> accessories = const {},
  }) async {
    final user = auth.currentUser;
    if (user == null) return;

    final existing = await _profiles.fetch(user.id);
    if (existing == null) {
      _profile = await _profiles.create(
        PlayerProfile(userId: user.id, ageGroup: ageGroup),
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
