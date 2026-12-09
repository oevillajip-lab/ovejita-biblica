// Estado general: mapa de aventura, paradas, zonas y minijuegos.
part of '../app_state.dart';

extension AppStateJuegos on AppState {
  /// Pide al servidor el mayor avance de todas las partidas (sin conexión
  /// queda el último guardado).
  Future<void> loadAlbumStops() async {
    if (offline || auth.currentUser == null) return;
    try {
      final n = await _client
          .rpc<dynamic>('album_paradas')
          .timeout(const Duration(seconds: 4));
      if (n is num && n.toInt() != preferences.albumStops) {
        await preferences.setAlbumStops(n.toInt());
        _avisar();
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.loadAlbumStops');
      // Sin respuesta: el álbum usa lo último guardado.
    }
  }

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
    _avisar();
  }

  /// Empieza una partida: gasta una Lámpara. Devuelve el número de partida
  /// o un mensaje para mostrar si no se pudo.
  Future<({int? playId, String? error})> startPlay(String kind) async {
    if (offline) return _startOffline(kind);
    try {
      final data = Map<String, dynamic>.from(
        await _client
                .rpc('start_play', params: {'p_kind': kind})
                .timeout(const Duration(seconds: 4))
            as Map,
      );
      _applyLamps(data);
      _avisar();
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
          error: Interfaz.f(
            'app_state.juegos.te_quedaste_sin_lamparas_la_proxima',
            'Te quedaste sin Lámparas. La próxima se enciende en {1} min. También ganas una leyendo un capítulo de la Biblia.',
            [minutes],
          ),
        );
      }
      return (
        playId: null,
        error: MensajesServidor.de(
          data['reason'] as String?,
          data['reason'] == 'limite_tiempo'
              ? Interfaz.t(
                  'app_state.juegos.por_hoy_ya_jugaste_el_tiempo',
                  'Por hoy ya jugaste el tiempo que eligieron tus padres. ¡Mañana más!',
                )
              : Interfaz.t(
                  'app_state.juegos.no_se_pudo_empezar_intenta_de',
                  'No se pudo empezar. Intenta de nuevo.',
                ),
        ),
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.startPlay');
      return _startOffline(kind);
    }
  }

  /// Sin conexión se puede jugar paradas y minijuegos con las Lámparas que
  /// ya se tienen (el servidor las vuelve a contar al recibir la partida).
  ({int? playId, String? error}) _startOffline(String kind) {
    _goOffline();
    if (kind != 'parada' && kind != 'minijuego') {
      return (
        playId: null,
        error: Interfaz.t(
          'app_state.juegos.para_esto_necesitas_conexion_a_internet',
          'Para esto necesitas conexión a internet.',
        ),
      );
    }
    if (lamps < 1) {
      lastPlayNoLamps = true;
      final wait = nextLampIn;
      final minutes = wait == null ? 0 : (wait.inSeconds / 60).ceil();
      return (
        playId: null,
        error: Interfaz.f(
          'app_state.juegos.te_quedaste_sin_lamparas_la_proxima_2',
          'Te quedaste sin Lámparas. La próxima se enciende en {1} min.',
          [minutes],
        ),
      );
    }
    _lamparas.gastar();
    _guardarLamparas();
    final id = -(++_localPlayIds);
    _playStarted[id] = DateTime.now();
    _playKind[id] = kind;
    _avisar();
    return (playId: id, error: null);
  }

  /// Guarda una actividad terminada de una parada, para poder salir y volver
  /// después sin perderla.
  Future<void> paradaAvance(int parada, Map<String, Object> prueba) async {
    if (offline) return;
    try {
      await _client
          .rpc('parada_avance', params: {'p_parada': parada, 'p_prueba': prueba})
          .timeout(const Duration(seconds: 4));
    } catch (fallo, pila) {
      // Sin conexión se sigue jugando: lo que se pierde es poder retomar.
      Errores.anotar(fallo, pila, 'app_state.paradaAvance');
    }
  }

  /// Lo que ya llevaba hecho en una parada que dejó por la mitad.
  Future<List<Map<String, Object>>> paradaRetomar(int parada) async {
    if (offline) return const [];
    try {
      final data = await _client
          .rpc('parada_retomar', params: {'p_parada': parada})
          .timeout(const Duration(seconds: 4));
      final hechas = (data as Map?)?['hechas'];
      if (hechas is! List) return const [];
      return [
        for (final h in hechas)
          if (h is Map && h['j'] is String)
            {'j': h['j'] as String, 'e': (h['e'] as num?)?.toInt() ?? 0},
      ];
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.paradaRetomar');
      return const [];
    }
  }

  /// `pruebas` es el detalle de cada prueba (`{'j': tipo, 'e': estrellas}`):
  /// con eso el servidor saca la nota de la parada y decide si se avanza.
  Future<Map<String, dynamic>?> completeStop(
    int playId,
    int index,
    int stars, {
    List<Map<String, Object>> pruebas = const [],
  }) async {
    if (playId < 0 || offline) {
      return _completeStopOffline(playId, index, stars, pruebas);
    }
    try {
      final data = Map<String, dynamic>.from(
        await _client
                .rpc(
                  'complete_stop',
                  params: {
                    'play_id': playId,
                    'stop_index': index,
                    'earned_stars': stars,
                    'pruebas': pruebas,
                  },
                )
                .timeout(const Duration(seconds: 5))
            as Map,
      );
      if (data['ok'] != true) return null;
      _applyMap(data);
      applyTotals(data);
      _playStarted.remove(playId);
      final won = await claimAccessories();
      if (won.isNotEmpty) data['accessories_won'] = won;
      return data;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.completeStop');
      return _completeStopOffline(playId, index, stars, pruebas);
    }
  }

  /// Parada terminada sin conexión: se anota y se adelanta el mapa en el
  /// teléfono para poder seguir jugando (el servidor lo confirma después).
  Future<Map<String, dynamic>> _completeStopOffline(
    int playId,
    int index,
    int stars,
    List<Map<String, Object>> pruebas,
  ) async {
    final firstTime = index == _stopsDone && stars >= 1;
    if (firstTime) _stopsDone++;
    if (stars > (_mapStars[index] ?? 0)) {
      _mapStars = {..._mapStars, index: stars};
    }
    final data = await _pendingResult(playId, 'parada', {
      'stop_index': index,
      'stars': stars,
      'pruebas': pruebas,
    });
    _avisar();
    return {...data, 'first_time': firstTime};
  }

  /// Abre la zona siguiente del mapa pagando Talentos. Devuelve un mensaje
  /// si no se pudo.
  Future<String?> unlockZone() async {
    if (offline) {
      return Interfaz.t(
        'app_state.juegos.no_hay_conexion_intenta_de_nuevo',
        'No hay conexión. Intenta de nuevo.',
      );
    }
    try {
      final data = Map<String, dynamic>.from(
        await _client.rpc('unlock_zone').timeout(const Duration(seconds: 5))
            as Map,
      );
      if (data['ok'] == true) {
        _zonesUnlocked = (data['zones_unlocked'] as num).toInt();
        applyTotals(data);
        return null;
      }
      return switch (data['reason']) {
        'no_talentos' => Interfaz.f(
          'app_state.juegos.necesitas_ganalos_completando_paradas_y_misiones',
          'Necesitas {1} {2}. Gánalos completando paradas y misiones.',
          [data['cost'], config.economy.coins],
        ),
        'zone_not_done' => Interfaz.t(
          'app_state.juegos.primero_termina_todas_las_paradas_de',
          'Primero termina todas las paradas de esta zona.',
        ),
        _ => Interfaz.t(
          'app_state.juegos.no_se_pudo_abrir_la_zona',
          'No se pudo abrir la zona.',
        ),
      };
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.unlockZone');
      return Interfaz.t(
        'app_state.juegos.no_hay_conexion_intenta_de_nuevo',
        'No hay conexión. Intenta de nuevo.',
      );
    }
  }

  /// Termina un minijuego del inicio (memoria, rompecabezas).
  Future<Map<String, dynamic>?> finishMinigame(int playId, int stars) async {
    if (playId < 0 || offline) {
      return _pendingResult(playId, 'minijuego', {
        'game': 'clasico',
        'level': 1,
        'stars': stars,
      });
    }
    try {
      final data = Map<String, dynamic>.from(
        await _client
                .rpc(
                  'finish_minigame',
                  params: {'play_id': playId, 'earned_stars': stars},
                )
                .timeout(const Duration(seconds: 5))
            as Map,
      );
      if (data['ok'] != true) return null;
      _playStarted.remove(playId);
      applyTotals(data);
      return data;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.finishMinigame');
      return _pendingResult(playId, 'minijuego', {
        'game': 'clasico',
        'level': 1,
        'stars': stars,
      });
    }
  }

  /// Mejoras compradas de un minijuego (mejora → escalón).
  Map<String, int> minigameUpgrades(String game) {
    final u = (_minigames[game] as Map?)?['upgrades'] as Map?;
    return {
      for (final e in (u ?? const {}).entries)
        e.key as String: (e.value as num).toInt(),
    };
  }

  Future<void> loadMinigames() async {
    if (offline || auth.currentUser == null) return;
    try {
      final data = Map<String, dynamic>.from(
        await _client
                .rpc('get_minigames')
                .timeout(const Duration(seconds: 4))
            as Map,
      );
      _applyMinigames(data);
      unawaited(
        SesionGuardada.merge(auth.currentUser!.id, {'minijuegos': data}),
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.loadMinigames');
    }
  }

  void _applyMinigames(Map<String, dynamic> data) {
    _minigames = Map<String, dynamic>.from(data['progress'] as Map? ?? {});
    _shop = Map<String, dynamic>.from(data['shop'] as Map? ?? {});
    _avisar();
  }

  /// Compra el siguiente escalón de una mejora. Devuelve un mensaje si no se pudo.
  Future<String?> buyUpgrade(String game, String kind) async {
    if (offline) {
      return Interfaz.t('app_state.juegos.no_hay_conexion', 'No hay conexión.');
    }
    try {
      final data = Map<String, dynamic>.from(
        await _client
                .rpc(
                  'buy_upgrade',
                  params: {'p_game': game, 'p_kind': kind},
                )
                .timeout(const Duration(seconds: 5))
            as Map,
      );
      if (data['ok'] != true) {
        return switch (data['reason']) {
          'no_talentos' => Interfaz.f(
            'app_state.juegos.te_faltan_talentos_cuesta',
            'Te faltan Talentos (cuesta {1}).',
            [data['price']],
          ),
          'max' => Interfaz.t(
            'app_state.juegos.ya_esta_al_maximo',
            'Ya está al máximo.',
          ),
          _ => Interfaz.t(
            'app_state.juegos.no_se_pudo_comprar',
            'No se pudo comprar.',
          ),
        };
      }
      applyTotals(data);
      await loadMinigames();
      return null;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.buyUpgrade');
      return Interfaz.t('app_state.juegos.no_hay_conexion', 'No hay conexión.');
    }
  }

  /// Guarda las cuentas de una partida (golpes, errores, corazones…) para que
  /// el servidor pueda premiar hazañas sin que haya que compilar: cada logro
  /// nuevo sobre esos datos se agrega en app_config.
  ///
  /// Si no hay conexión no pasa nada: la hazaña simplemente no se cuenta (los
  /// premios de la partida sí se mandan después, por su propia cola).
  Future<void> partidaDatos(int playId, Map<String, int> datos) async {
    if (playId < 0 || offline || datos.isEmpty) return;
    try {
      await _client
          .rpc('partida_datos', params: {'p_play_id': playId, 'p_datos': datos})
          .timeout(const Duration(seconds: 4));
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.partidaDatos');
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
    if (playId < 0 || offline) {
      return _minigameOffline(playId, game, level, pendiente);
    }
    try {
      final data = Map<String, dynamic>.from(
        await _client
                .rpc(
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
                )
                .timeout(const Duration(seconds: 5))
            as Map,
      );
      if (data['ok'] != true) return null;
      _playStarted.remove(playId);
      applyTotals(data);
      await loadMinigames();
      return data;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.finishMinigame2');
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
      final uid = auth.currentUser?.id;
      if (uid != null) {
        unawaited(
          SesionGuardada.merge(uid, {
            'minijuegos': {'progress': _minigames, 'shop': _shop},
          }),
        );
      }
    }
    final data = await _pendingResult(playId, 'minijuego', pendiente);
    _avisar();
    return {...data, 'level': level};
  }
}
