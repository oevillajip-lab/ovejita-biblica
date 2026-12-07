import 'package:supabase_flutter/supabase_flutter.dart';

import '../economy/economy_names.dart';
import '../economy/reglas_economia.dart';
import '../mascot/mascot.dart';
import '../profile/age_group.dart';
import '../errores/errores.dart';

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
    this.aventura = const {},
  });

  /// Reglas de la aventura (app_config 'aventura'): de qué está hecha una
  /// parada y qué hace falta para aprobarla. El servidor es quien manda.
  final Map<String, dynamic> aventura;

  /// Ligas de desafíos (app_config 'ligas'): umbrales y nombres.
  final Map<String, dynamic> ligas;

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

/// Lee la configuración desde Supabase. Si algo falla, devuelve los valores
/// por defecto para que la app siempre funcione.
class RemoteConfigService {
  RemoteConfigService(this._client);

  final SupabaseClient? _client;

  Future<RemoteConfig> load() async {
    final client = _client;
    if (client == null) return RemoteConfig.defaults;

    try {
      final configRows = await client.from('app_config').select('key, value');
      final gameRows = await client.from('games').select();

      final values = {
        for (final row in configRows) row['key'] as String: row['value'],
      };

      final features =
          (values['features'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, v == true),
          ) ??
          RemoteConfig.defaults.features;

      return RemoteConfig(
        mainCharacterId:
            values['main_character'] as String? ??
            RemoteConfig.defaults.mainCharacterId,
        economy: values['economy'] is Map<String, dynamic>
            ? EconomyNames.fromJson(values['economy'] as Map<String, dynamic>)
            : RemoteConfig.defaults.economy,
        features: features,
        games: {
          for (final row in gameRows)
            row['id'] as String: RemoteGameEntry.fromRow(row),
        },
        hunger: values['hambre'] is Map<String, dynamic>
            ? HungerRules.fromJson(values['hambre'] as Map<String, dynamic>)
            : HungerRules.defaults,
        aventura: values['aventura'] is Map<String, dynamic>
            ? values['aventura'] as Map<String, dynamic>
            : const {},
        ligas: values['ligas'] is Map<String, dynamic>
            ? values['ligas'] as Map<String, dynamic>
            : const {},
        intercambios: values['intercambios'] is Map<String, dynamic>
            ? values['intercambios'] as Map<String, dynamic>
            : const {},
        reglas: values['economia'] is Map<String, dynamic>
            ? ReglasEconomia.fromJson(
                values['economia'] as Map<String, dynamic>,
              )
            : ReglasEconomia.defaults,
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'remote_config.load');
      return RemoteConfig.defaults;
    }
  }
}
