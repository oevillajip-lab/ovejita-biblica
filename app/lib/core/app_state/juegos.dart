// Estado general: mapa de aventura, paradas, zonas y minijuegos.
part of '../app_state.dart';

extension AppStateJuegos on AppState {
  Future<dynamic> _rpc(String fn, [Map<String, dynamic>? p]) {
    final call = _client.rpc<dynamic>(fn, params: p);
    return call.timeout(const Duration(seconds: 5));
  }

  /// Pide al servidor el mayor avance de todas las partidas (sin conexión
  /// queda el último guardado).
  Future<void> loadAlbumStops() async {
    if (offline || auth.currentUser == null) return;
    try {
      final n = await _rpc('album_paradas');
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
    if (zones != null) {
      // Un mundo nuevo: se guardan las preguntas de los que siguen.
      final mundoNuevo = zones > _zonesUnlocked;
      _zonesUnlocked = zones;
      if (mundoNuevo && !offline) {
        unawaited(renovarPreguntasGuardadas(forzar: true));
      }
    }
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
    // Un minijuego arranca al instante, en el teléfono, haya o no conexión:
    // el servidor se entera por detrás, cuando la partida llega (sync_offline
    // la valida y vuelve a contar las Lámparas).
    // Lo mismo Trivia y ¡A girar! con preguntas guardadas en el teléfono:
    // se juega con ellas, sin preguntarle nada a la red.
    if (kind == 'minijuego' || _conPreguntasDelTelefono(kind)) {
      return _startLocal(kind);
    }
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
        _empezoPartida(id);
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

  /// Sin conexión se puede jugar lo que diga el servidor (de fábrica:
  /// paradas, minijuegos, Trivia y ¡A girar!) con las Lámparas que ya se
  /// tienen (el servidor las vuelve a contar al recibir la partida).
  ({int? playId, String? error}) _startOffline(String kind) {
    _goOffline();
    return _startLocal(kind);
  }

  /// Trivia o ¡A girar! con preguntas nuevas guardadas en el teléfono.
  bool _conPreguntasDelTelefono(String kind) =>
      (kind == 'trivia' || kind == 'girar') &&
      PreguntasGuardadas.instancia.cantidad > 0;

  /// Empieza una partida en el teléfono, sin preguntarle nada a la red.
  ({int? playId, String? error}) _startLocal(String kind) {
    if (!config.juegosSinConexion.contains(kind)) {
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
    _empezoPartida(id);
    _avisar();
    return (playId: id, error: null);
  }

  void _empezoPartida(int id) {
    _ultimaPartida = id;
    // Lo anotado sin conexión de la partida anterior ya quedó guardado.
    _tramo = null;
  }

  /// Una respuesta de Trivia o ¡A girar! corregida en el teléfono (sin
  /// conexión). Queda guardada como partida pendiente; al volver internet el
  /// servidor la vuelve a corregir y paga (sync_offline).
  void anotarRespuestaSinConexion(int pregunta, int opcion) {
    final id = _ultimaPartida;
    final kind = id == null ? null : _playKind[id];
    if (id == null || (kind != 'trivia' && kind != 'girar')) return;
    final tramo = _tramo ??= _TramoSinConexion(
      playId: id,
      kind: kind!,
      clientId: PartidaPendiente.newId(),
      // Un tramo nuevo de una partida ya enviada empieza ahora.
      inicio: _playStarted[id] ?? DateTime.now(),
    );
    tramo.respuestas.add({'q': pregunta, 'o': opcion});
    final user = auth.currentUser;
    if (user == null) return;
    unawaited(
      PartidasPendientes.poner(
        user.id,
        tramo.comoPendiente(),
      ).then((_) => _countPending()),
    );
    if (offline) {
      _goOffline();
      return;
    }
    // Con internet (o eso parece) todo sigue como si nada: las respuestas
    // se mandan por detrás un rato después de la última, sin avisos ni
    // esperas, y la partida no se festeja otra vez al llegar.
    _silenciosas.add(tramo.clientId);
    _envioRespuestas?.cancel();
    _envioRespuestas = Timer(
      const Duration(seconds: 20),
      () => unawaited(syncPending()),
    );
  }

  /// Pide al servidor preguntas nuevas para jugar sin conexión (las jugadas
  /// se cambian por otras).
  /// Pide al servidor preguntas nuevas para jugar sin conexión: al azar de
  /// cada categoría (Trivia y ¡A girar!) y las del mundo actual de la
  /// Aventura y los siguientes (cuántos, lo dice el servidor), así se puede
  /// avanzar sin internet.
  Future<void> renovarPreguntasGuardadas({bool forzar = false}) async {
    if (auth.currentUser == null || offline) return;
    final guardadas = PreguntasGuardadas.instancia;
    final zonas = AdventureMap.cached?.zones ?? const [];
    final desde = (zonesUnlocked - 1).clamp(0, zonas.length);
    final hasta = (desde + 1 + guardadas.mundosAdelante).clamp(0, zonas.length);
    final libros = {
      for (final z in zonas.sublist(desde, hasta))
        for (final st in z.stops) st.bookId,
    };
    await guardadas.renovar(
      _client,
      libros: libros.isEmpty ? null : libros.toList(),
      forzar: forzar,
    );
  }

  /// Guarda una actividad terminada de una parada, para poder salir y volver
  /// después sin perderla.
  Future<void> paradaAvance(int parada, Map<String, Object> prueba) async {
    if (offline) return;
    try {
      final p = {'p_parada': parada, 'p_prueba': prueba};
      await _rpc('parada_avance', p);
    } catch (fallo, pila) {
      // Sin conexión se sigue jugando: lo que se pierde es poder retomar.
      Errores.anotar(fallo, pila, 'app_state.paradaAvance');
    }
  }

  /// Lo que ya llevaba hecho en una parada que dejó por la mitad.
  Future<List<Map<String, Object>>> paradaRetomar(int parada) async {
    if (offline) return const [];
    try {
      final p = {'p_parada': parada};
      final data = await _rpc('parada_retomar', p);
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
      final raw = await _rpc('complete_stop', {
        'play_id': playId,
        'stop_index': index,
        'earned_stars': stars,
        'pruebas': pruebas,
      });
      final data = Map<String, dynamic>.from(raw as Map);
      if (data['ok'] != true) return null;
      // Las estrellas de esta parada quedan en el mapa ya mismo (el
      // servidor manda la nota de la parada, no el mapa entero).
      final nota = (data['stars'] as num?)?.toInt();
      if (nota != null && nota > (_mapStars[index] ?? 0)) {
        _mapStars = {..._mapStars, index: nota};
      }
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

  /// Cuánto cuesta abrir el mundo siguiente según las estrellas del mundo
  /// terminado (lo calcula el servidor). Null sin conexión o si falla.
  Future<PrecioMundo?> precioMundo() async {
    if (offline) return null;
    try {
      final raw = await _rpc('precio_mundo');
      final data = Map<String, dynamic>.from(raw as Map);
      if (data['ok'] != true) return null;
      return PrecioMundo.desde(data);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.precioMundo');
      return null;
    }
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
      final raw = await _rpc('unlock_zone');
      final data = Map<String, dynamic>.from(raw as Map);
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
      final raw = await _rpc('finish_minigame', {
        'play_id': playId,
        'earned_stars': stars,
      });
      final data = Map<String, dynamic>.from(raw as Map);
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
      final raw = await _rpc('get_minigames');
      final data = Map<String, dynamic>.from(raw as Map);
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
      final p = {'p_game': game, 'p_kind': kind};
      final raw = await _rpc('buy_upgrade', p);
      final data = Map<String, dynamic>.from(raw as Map);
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
          'nivel' => Interfaz.f(
            'app_state.juegos.llega_al_nivel_para_mejorar',
            'Llega al nivel {1} del juego para mejorarla.',
            [data['nivel_necesario']],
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
  /// Antes de cerrar una partida que empezó con conexión: si en medio la
  /// app se creyó sin ella, se prueba una vez más (así no queda el premio
  /// «pendiente» con internet funcionando).
  Future<void> revisarAntesDeCerrar(int playId) async {
    if (playId > 0) await enLinea();
  }

  Future<void> partidaDatos(int playId, Map<String, int> datos) async {
    if (playId < 0 || offline || datos.isEmpty) return;
    try {
      final p = {'p_play_id': playId, 'p_datos': datos};
      await _rpc('partida_datos', p);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.partidaDatos');
    }
  }

  /// Termina un minijuego con nivel alcanzado y lo juntado. Es instantáneo:
  /// el resultado y lo ganado se calculan y se muestran en el teléfono, y la
  /// partida se manda por detrás (el servidor pone los topes y, al
  /// contestar, la billetera queda con su cuenta).
  Future<Map<String, dynamic>?> finishMinigame2(
    int playId,
    int stars, {
    required String game,
    required int level,
    int espigas = 0,
    int talentos = 0,
    int lamps = 0,
    Map<String, int> conteo = const {},
  }) => _minigameLocal(playId, game, level, {
    'game': game,
    'level': level,
    'stars': stars,
    'espigas': espigas,
    'talentos': talentos,
    'lamps': lamps,
    // La cuenta del puntaje: el servidor la vuelve puntos al recibirla.
    if (conteo.isNotEmpty) 'conteo': conteo,
  });

  /// Minijuego terminado: el nivel sube y lo ganado se suma ya en el teléfono;
  /// la partida queda guardada y se manda por detrás, sin avisar ni esperar.
  Future<Map<String, dynamic>> _minigameLocal(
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
        final copia = {'progress': _minigames, 'shop': _shop};
        unawaited(SesionGuardada.merge(uid, {'minijuegos': copia}));
      }
    }
    int n(String k) => (pendiente[k] as num?)?.toInt() ?? 0;
    _espigas += n('espigas');
    _talentos += n('talentos');
    await _guardarPendienteEnSilencio(playId, 'minijuego', pendiente);
    _avisar();
    return {
      'ok': true,
      'level': level,
      'espigas_awarded': n('espigas'),
      'talentos_awarded': n('talentos'),
      'lamps_awarded': n('lamps'),
    };
  }
}
