import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../economy/economy_names.dart';
import '../economy/reglas_economia.dart';
import '../errores/errores.dart';
import '../mascot/mascot.dart';
import '../profile/age_group.dart';
import 'entrada_juego.dart';

export 'entrada_juego.dart';

/// Estado de un minijuego según el servidor (tabla `games`).
class RemoteGameEntry {
  const RemoteGameEntry({
    required this.id,
    required this.enabled,
    required this.ageGroups,
    required this.sortOrder,
    this.config = const {},
    this.estado = 'disponible',
    this.aviso,
    this.nombre,
    this.portada,
  });

  final String id;
  final bool enabled;
  final Set<AgeGroup> ageGroups;
  final int sortOrder;
  final Map<String, dynamic> config;

  /// disponible, proximamente o no_disponible (se cambia en el servidor).
  final String estado;

  /// Frase corta debajo del juego (por ejemplo «En mantenimiento»).
  final String? aviso;

  /// Nombre y portada para un juego que todavía no está en la app.
  final String? nombre;
  final String? portada;

  bool get disponible => estado == 'disponible';

  /// Se ve solo entre `config.visible_desde` y `config.visible_hasta`
  /// (AAAA-MM-DD, del servidor; sin fechas, siempre). Para juegos de una
  /// fecha: Navidad, Semana Santa…
  bool get enFecha {
    final ahora = DateTime.now();
    final desde = DateTime.tryParse('${config['visible_desde'] ?? ''}');
    final hasta = DateTime.tryParse('${config['visible_hasta'] ?? ''}');
    return (desde == null || !ahora.isBefore(desde)) &&
        (hasta == null || ahora.isBefore(hasta.add(const Duration(days: 1))));
  }

  /// Lleva la etiqueta «¡Nuevo!» hasta la fecha `config.nuevo_hasta`
  /// (AAAA-MM-DD, del servidor).
  bool get nuevo {
    final hasta = DateTime.tryParse('${config['nuevo_hasta'] ?? ''}');
    return hasta != null &&
        DateTime.now().isBefore(hasta.add(const Duration(days: 1)));
  }

  bool get proximamente => estado == 'proximamente';

  factory RemoteGameEntry.fromRow(Map<String, dynamic> row) {
    return RemoteGameEntry(
      id: row['id'] as String,
      enabled: row['enabled'] as bool? ?? false,
      ageGroups: (row['age_groups'] as List<dynamic>? ?? const [])
          .map((v) => AgeGroup.fromDb(v as String))
          .toSet(),
      sortOrder: row['sort_order'] as int? ?? 100,
      config: (row['config'] as Map<String, dynamic>?) ?? const {},
      estado: row['estado'] as String? ?? 'disponible',
      aviso: row['aviso'] as String?,
      nombre: row['nombre'] as String?,
      portada: row['portada'] as String?,
    );
  }
}

/// Configuración que llega del servidor. Controla qué personaje, qué moneda y
/// qué juegos ve el jugador, sin publicar otra versión de la app.
class RemoteConfig {
  const RemoteConfig({
    required this.mainCharacterId,
    required this.economy,
    required this.features,
    required this.games,
    this.hunger = HungerRules.defaults,
    this.reglas = ReglasEconomia.defaults,
    this.intercambios = const {},
    this.ligas = const {},
    this.desafios = const {},
    this.aventura = const {},
    this.conexion = const {},
    this.offline = const {},
    this.puntaje = const {},
    this.entrada = EntradaJuego.defaults,
  });

  /// Cómo se arma la entrada de los juegos (app_config 'entrada_juego').
  final EntradaJuego entrada;

  /// Puntaje de los minijuegos (app_config 'puntaje'): por juego, cuánto
  /// vale cada cosa. El servidor lo vuelve a calcular con sus topes.
  final Map<String, dynamic> puntaje;

  /// Cuánto vale cada cosa en [juego] (bloque, espiga, fila...).
  Map<String, int> pesosDe(String juego) {
    final p = (puntaje[juego] as Map?)?['puntos'];
    return p is Map
        ? {
            for (final e in p.entries)
              if (e.value is num) '${e.key}': (e.value as num).toInt(),
          }
        : const {};
  }

  /// Jugar sin conexión (app_config 'offline'): juegos (qué se puede jugar
  /// sin conexión) y premios (por juego; el servidor los aplica al cobrar).
  final Map<String, dynamic> offline;

  /// Juegos que se pueden jugar sin conexión (de fábrica, los cuatro).
  Set<String> get juegosSinConexion {
    final j = offline['juegos'];
    return j is List
        ? {for (final k in j) '$k'}
        : const {'parada', 'minijuego', 'trivia', 'girar'};
  }

  /// Cómo se maneja la señal (app_config 'conexion'): espera_ms (cuánto se
  /// espera al servidor antes de seguir sin conexión) y reintento_min (cada
  /// cuánto se vuelve a probar con señal mala). Ver [Red].
  final Map<String, dynamic> conexion;

  /// Reglas de la aventura (app_config 'aventura'): de qué está hecha una
  /// parada y qué hace falta para aprobarla. El servidor es quien manda.
  final Map<String, dynamic> aventura;

  /// Ligas de desafíos (app_config 'ligas'): umbrales y nombres.
  final Map<String, dynamic> ligas;

  /// Desafíos (app_config 'desafios'): qué juegos se pueden desafiar
  /// («juegos») y los ajustes de cada minijuego.
  final Map<String, dynamic> desafios;

  /// Intercambios entre amigos (app_config 'intercambios'): activo,
  /// solo_repetidos, regalar... El servidor es quien valida.
  final Map<String, dynamic> intercambios;

  final String mainCharacterId;

  /// Lámparas y niveles (app_config 'economia').
  final ReglasEconomia reglas;

  /// Reglas del hambre de la ovejita.
  final HungerRules hunger;

  /// Nombres de Pasos, Espigas, Talentos y niveles.
  final EconomyNames economy;
  final Map<String, bool> features;
  final Map<String, RemoteGameEntry> games;

  bool isFeatureOn(String key) => features[key] ?? false;

  /// Valores usados si no hay conexión o el servidor no responde.
  static final defaults = RemoteConfig(
    mainCharacterId: 'ovejita',
    economy: EconomyNames.defaults,
    features: {'story_map': true, 'daily_challenge': true, 'videos': false},
    games: {
      'memoria': RemoteGameEntry(
        id: 'memoria',
        enabled: true,
        ageGroups: {
          AgeGroup.kids3to6,
          AgeGroup.kids7to11,
          AgeGroup.teens12to17,
          AgeGroup.adults,
        },
        sortOrder: 10,
      ),
      'rompecabezas': RemoteGameEntry(
        id: 'rompecabezas',
        enabled: true,
        ageGroups: {
          AgeGroup.kids3to6,
          AgeGroup.kids7to11,
          AgeGroup.teens12to17,
          AgeGroup.adults,
        },
        sortOrder: 20,
      ),
      'honda': RemoteGameEntry(
        id: 'honda',
        enabled: true,
        ageGroups: {
          AgeGroup.kids3to6,
          AgeGroup.kids7to11,
          AgeGroup.teens12to17,
          AgeGroup.adults,
        },
        sortOrder: 30,
      ),
      'figura': RemoteGameEntry(
        id: 'figura',
        enabled: true,
        ageGroups: {
          AgeGroup.kids3to6,
          AgeGroup.kids7to11,
          AgeGroup.teens12to17,
          AgeGroup.adults,
        },
        sortOrder: 32,
      ),
      'rebano': RemoteGameEntry(
        id: 'rebano',
        enabled: true,
        ageGroups: {
          AgeGroup.kids3to6,
          AgeGroup.kids7to11,
          AgeGroup.teens12to17,
          AgeGroup.adults,
        },
        sortOrder: 34,
      ),
      'viajera': RemoteGameEntry(
        id: 'viajera',
        enabled: true,
        ageGroups: {
          AgeGroup.kids3to6,
          AgeGroup.kids7to11,
          AgeGroup.teens12to17,
          AgeGroup.adults,
        },
        sortOrder: 36,
      ),
      'salta': RemoteGameEntry(
        id: 'salta',
        enabled: true,
        ageGroups: {
          AgeGroup.kids3to6,
          AgeGroup.kids7to11,
          AgeGroup.teens12to17,
          AgeGroup.adults,
        },
        sortOrder: 38,
      ),
      'bloques': RemoteGameEntry(
        id: 'bloques',
        enabled: true,
        ageGroups: {
          AgeGroup.kids3to6,
          AgeGroup.kids7to11,
          AgeGroup.teens12to17,
          AgeGroup.adults,
        },
        sortOrder: 40,
      ),
      'encuentra': RemoteGameEntry(
        id: 'encuentra',
        enabled: true,
        ageGroups: {
          AgeGroup.kids3to6,
          AgeGroup.kids7to11,
          AgeGroup.teens12to17,
          AgeGroup.adults,
        },
        sortOrder: 42,
      ),
      'laberinto': RemoteGameEntry(
        id: 'laberinto',
        enabled: true,
        ageGroups: {
          AgeGroup.kids3to6,
          AgeGroup.kids7to11,
          AgeGroup.teens12to17,
          AgeGroup.adults,
        },
        sortOrder: 44,
      ),
      'trivia': RemoteGameEntry(
        id: 'trivia',
        enabled: true,
        ageGroups: {AgeGroup.kids7to11, AgeGroup.teens12to17, AgeGroup.adults},
        sortOrder: 40,
      ),
    },
  );
}

/// Lee la configuración desde Supabase. Si algo falla o hay poca señal,
/// usa la última copia guardada o los valores por defecto.
class RemoteConfigService {
  RemoteConfigService(this._client);

  final SupabaseClient? _client;
  static const _cacheKey = 'remote_config_cache_v1';

  Future<RemoteConfig> load() async {
    final client = _client;
    if (client == null) return await _leerCache() ?? RemoteConfig.defaults;

    try {
      final resultados = await Future.wait([
        client.from('app_config').select('key, value'),
        client.from('games').select(),
      ]).timeout(const Duration(seconds: 4));

      final configRows = resultados[0];
      final gameRows = resultados[1];

      unawaited(_guardarCache(configRows, gameRows));

      return _armarConfig(configRows, gameRows);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'remote_config.load');
      return await _leerCache() ?? RemoteConfig.defaults;
    }
  }

  RemoteConfig _armarConfig(List<dynamic> configRows, List<dynamic> gameRows) {
    final values = <String, dynamic>{
      for (final row in configRows)
        if (row is Map && row['key'] is String)
          row['key'] as String: row['value'],
    };

    final features =
        (values['features'] as Map?)?.map(
          (k, v) => MapEntry(k.toString(), v == true),
        ) ??
        RemoteConfig.defaults.features;

    final games = <String, RemoteGameEntry>{
      for (final row in gameRows)
        if (row is Map && row['id'] is String)
          row['id'] as String: RemoteGameEntry.fromRow(
            Map<String, dynamic>.from(row),
          ),
    };

    return RemoteConfig(
      mainCharacterId:
          values['main_character'] as String? ??
          RemoteConfig.defaults.mainCharacterId,
      economy: values['economy'] is Map
          ? EconomyNames.fromJson(
              Map<String, dynamic>.from(values['economy'] as Map),
            )
          : RemoteConfig.defaults.economy,
      features: features,
      games: games.isEmpty ? RemoteConfig.defaults.games : games,
      hunger: values['hambre'] is Map
          ? HungerRules.fromJson(
              Map<String, dynamic>.from(values['hambre'] as Map),
            )
          : HungerRules.defaults,
      aventura: values['aventura'] is Map
          ? Map<String, dynamic>.from(values['aventura'] as Map)
          : const {},
      desafios: values['desafios'] is Map
          ? Map<String, dynamic>.from(values['desafios'] as Map)
          : const {},
      ligas: values['ligas'] is Map
          ? Map<String, dynamic>.from(values['ligas'] as Map)
          : const {},
      conexion: values['conexion'] is Map
          ? Map<String, dynamic>.from(values['conexion'] as Map)
          : const {},
      offline: values['offline'] is Map
          ? Map<String, dynamic>.from(values['offline'] as Map)
          : const {},
      puntaje: values['puntaje'] is Map
          ? Map<String, dynamic>.from(values['puntaje'] as Map)
          : const {},
      entrada: values['entrada_juego'] is Map
          ? EntradaJuego.fromJson(
              Map<String, dynamic>.from(values['entrada_juego'] as Map),
            )
          : EntradaJuego.defaults,
      intercambios: values['intercambios'] is Map
          ? Map<String, dynamic>.from(values['intercambios'] as Map)
          : const {},
      reglas: values['economia'] is Map
          ? ReglasEconomia.fromJson(
              Map<String, dynamic>.from(values['economia'] as Map),
            )
          : ReglasEconomia.defaults,
    );
  }

  Future<void> _guardarCache(
    List<dynamic> configRows,
    List<dynamic> gameRows,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cacheKey,
        jsonEncode({'config': configRows, 'games': gameRows}),
      );
    } catch (fallo, pila) {
      // Si no se pudo guardar la copia, la app sigue andando con lo que ya
      // bajó, pero el próximo arranque sin señal va a usar una copia vieja.
      // Eso tiene que verse en los errores, no desaparecer.
      Errores.anotar(fallo, pila, 'remote_config.guardarCache');
    }
  }

  Future<RemoteConfig?> _leerCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null || raw.isEmpty) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return _armarConfig(
        map['config'] as List<dynamic>? ?? const [],
        map['games'] as List<dynamic>? ?? const [],
      );
    } catch (fallo, pila) {
      // Una copia que no se puede leer deja a la app con los valores por
      // defecto: sin la lista de juegos del servidor y sin la economía. Es
      // justo lo que no puede pasar en silencio.
      Errores.anotar(fallo, pila, 'remote_config.leerCache');
      return null;
    }
  }
}
