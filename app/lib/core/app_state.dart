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
import 'offline/cola_acciones.dart';
import 'offline/copia_local.dart';
import 'offline/lamparas.dart';
import 'offline/partidas_pendientes.dart';
import 'offline/preguntas_guardadas.dart';
import 'offline/sesion_guardada.dart';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'errores/errores.dart';
import '../features/adventure/adventure_map.dart';
import '../features/bible/estudio/estudio_biblia.dart';

import 'profile/age_group.dart';
import 'profile/parental_control_service.dart';
import 'profile/player_profile.dart';
import 'profile/profile_repository.dart';
import 'progress/player_level.dart';
import 'resources/recursos.dart';
import 'settings/app_preferences.dart';
import 'mascot/reacciones.dart';
import 'servidor/equipo.dart';
import 'servidor/mensajes_servidor.dart';
import 'servidor/red.dart';
import 'interfaz/interfaz.dart';
import 'update/update_service.dart';
import 'novedades/novedades.dart';

part 'app_state/billetera.dart';
part 'app_state/conexion.dart';
part 'app_state/juegos.dart';
part 'app_state/lecturas.dart';
part 'app_state/modelos.dart';
part 'app_state/sesion.dart';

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

/// Estado central de la app: configuración remota, sesión, perfil y mascota.
/// Las pantallas lo escuchan y se redibujan cuando cambia.
class AppState extends ChangeNotifier {
  /// Para las partes que están en otros archivos (notifyListeners
  /// solo se puede llamar desde la propia clase).
  void _avisar() => notifyListeners();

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
    // Niveles con la base del servidor (economia.niveles.base).
    PlayerLevel.base = config.reglas.nivelBase;
    PlayerLevel.pasosPorNivel = config.economy.pasosPorNivel;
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

  /// Semillas que dio la última lectura (reto del rebaño o del día).
  int semillasUltimaLectura = 0;

  /// No hay conexión con el servidor ahora.
  bool get offline => _offline;

  int _pending = 0;

  /// Partidas jugadas sin conexión que todavía no se mandaron.
  int get pendingCount => _pending;

  /// Premios que llegaron al reconectarse (la pantalla de inicio los muestra
  /// y lo pone en null).
  final premiosRecibidos = ValueNotifier<PremiosRecibidos?>(null);

  Timer? _reconnect;
  Duration? _cadaReintento;

  /// Ya se está midiendo la conexión por una consulta que falló.
  bool _midiendo = false;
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

  /// Partidas empezadas: cuándo (para anotarlas si se corta internet).
  final _playStarted = <int, DateTime>{};
  final _playKind = <int, String>{};
  int _localPlayIds = 0;

  /// El envío de partidas guardadas: uno a la vez (y si cae otra en medio,
  /// sale después).
  bool _sincronizando = false;
  bool _otraVez = false;

  /// Partidas guardadas cuyo premio ya se mostró en el teléfono: al llegar al
  /// servidor no se festejan de nuevo.
  final _silenciosas = <String>{};

  /// La última partida que empezó (para anotar respuestas sin conexión).
  int? _ultimaPartida;

  /// Respuestas sin conexión de la partida de preguntas en curso.
  _TramoSinConexion? _tramo;

  /// Manda las respuestas de Trivia y ¡A girar! un rato después de la última.
  Timer? _envioRespuestas;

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

  /// Máximo de Lámparas que se recargan solas (lo dice el servidor).
  int get lampsMax => _lamparas.maximo;

  String? _slot;
  late final _lamparas = Lamparas(
    maximo: config.reglas.lamparasMax,
    recarga: config.reglas.recargaSegundos,
  );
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

  Map<String, int> _ownedAccessories = const {};

  /// Accesorios que tiene el jugador (id → cantidad).
  Map<String, int> get ownedAccessories => _ownedAccessories;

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

  /// Vuelve a leer la partida (avance del mapa incluido).
  Future<void> loadMapProgress() => loadWallet();

  /// Si el último intento de jugar falló por falta de Lámparas.
  bool lastPlayNoLamps = false;

  Map<String, dynamic> _minigames = const {};
  Map<String, dynamic> _shop = const {};

  /// Precios de la tienda de mejoras: juego → mejora → lista de precios.
  Map<String, dynamic> get minigameShop => _shop;

  /// Nivel guardado de un minijuego (empieza en 1).
  int minigameLevel(String game) =>
      ((_minigames[game] as Map?)?['level'] as num?)?.toInt() ?? 1;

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

  /// Historias vistas sin conexión, para mandar al volver.
  final Set<String> _historiasPendientes = {};

  bool _coverDone = false;

  /// La portada (con JUGAR) se muestra al abrir la app hasta que se toca JUGAR.
  bool get coverDone => _coverDone;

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

  /// Desde el aviso de sin conexión: vuelve a intentar.
  Future<void> retryConnection() => checkConnection();

  void _setStage(AppStage stage) {
    _stage = stage;
    notifyListeners();
    _ajustarLatido();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _reconnect?.cancel();
    _envioRespuestas?.cancel();
    _latido?.cancel();
    _lifecycle?.dispose();
    premiosRecibidos.dispose();
    super.dispose();
  }
}

/// Espera [f] para seguir, pero si falla lo anota y sigue igual (lo que
/// falte se carga después, sin frenar la entrada al juego).
Future<void> sinFrenar(Future<void> f, String lugar) async {
  try {
    await f;
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, lugar);
  }
}
