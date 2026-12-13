// Estado general: monedas, espigas, lamparitas, accesorios y comida.
part of '../app_state.dart';

extension AppStateBilletera on AppState {
  /// Aplica los totales que devolvió el servidor (`steps`, `espigas`,
  /// `talentos`). Los que no vienen quedan igual. Si con esto subió de
  /// nivel, devuelve el nivel nuevo.
  int? applyTotals(Map<String, dynamic> data) {
    final before = level.level;
    _steps = (data['steps'] as num?)?.toInt() ?? _steps;
    _espigas = (data['espigas'] as num?)?.toInt() ?? _espigas;
    _talentos = (data['talentos'] as num?)?.toInt() ?? _talentos;
    _applyLamps(data);
    _avisar();
    final after = level.level;
    return after > before ? after : null;
  }

  void _applyLamps(Map<String, dynamic> data) {
    final l = (data['lamps'] as num?)?.toInt();
    if (l == null) return;
    _lamparas.delServidor(
      l,
      (data['next_lamp_in'] as num?)?.toInt(),
      tope: (data['lamps_max'] as num?)?.toInt(),
      segundos: (data['lamps_recarga'] as num?)?.toInt(),
    );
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
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.loadWallet');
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
      final nuevos = [
        for (final x in data['new'] as List? ?? const []) x as String,
      ];
      Novedades.instancia.agregar('accesorio', nuevos);
      return nuevos;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.claimAccessories');
      return const [];
    }
  }

  void _applyAccessories(Map<String, dynamic> items) {
    _ownedAccessories = {
      for (final e in items.entries) e.key: (e.value as num).toInt(),
    };
    _avisar();
  }

  /// Le da una espiga a la ovejita. Devuelve un mensaje si no se pudo.
  Future<String?> feedMascot() async {
    final current = _mascot;
    if (current == null) return null;
    // Sin conexión come igual: decide el teléfono con su hora y lo que ya
    // tiene guardado, y el servidor lo anota al volver internet.
    if (offline) return _comerSinConexion(current);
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
        _avisar();
        return null;
      }
      return _mensajeComida(
        '${data['reason']}',
        current,
        (data['cost'] as num?)?.toInt() ?? config.hunger.mealCost,
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.feedMascot');
      senalDudosa();
      return _comerSinConexion(current);
    }
  }

  String _mensajeComida(String motivo, Mascot current, int costo) =>
      switch (motivo) {
        'no_food' => Interfaz.f(
          'app_state.billetera.una_comida_cuesta_ganalas_jugando_y',
          'Una comida cuesta {1} {2}. Gánalas jugando y con las misiones.',
          [costo, config.economy.food],
        ),
        'full' => Interfaz.f(
          'app_state.billetera.la_panza_de_ya_esta_llena',
          'La panza de {1} ya está llena.',
          [current.name],
        ),
        _ => Interfaz.t(
          'app_state.billetera.no_se_pudo_dar_de_comer',
          'No se pudo dar de comer. Intenta de nuevo.',
        ),
      };

  /// Comida sin conexión: la misma regla que el servidor (cuesta lo que
  /// dice app_config 'hambre' y deja la panza llena), con la hora del
  /// teléfono. Queda guardada para mandarse al volver internet (el servidor
  /// la vuelve a revisar y descuenta las espigas).
  Future<String?> _comerSinConexion(Mascot current) async {
    final rules = config.hunger;
    final ahora = DateTime.now();
    if (current.hungerAt(ahora, rules) <= 0) {
      return _mensajeComida('full', current, rules.mealCost);
    }
    if (_espigas < rules.mealCost) {
      return _mensajeComida('no_food', current, rules.mealCost);
    }
    _espigas -= rules.mealCost;
    _mascot = current.copyWith(hunger: 0, lastFedAt: ahora);
    final user = auth.currentUser;
    if (user != null) {
      unawaited(
        SesionGuardada.merge(user.id, {'ovejita': _mascot!.toCacheRow()}),
      );
    }
    await _addPending(
      PartidaPendiente(
        id: PartidaPendiente.newId(),
        kind: 'comida',
        startedAt: ahora,
        finishedAt: ahora,
        data: const {},
      ),
    );
    _avisar();
    return null;
  }

  /// Al empezar una partida: ¿aparece una lamparita? Lo decide el servidor
  /// (sin conexión, no).
  Future<bool> sortearLampara(int playId) async {
    if (playId < 0) return false;
    try {
      final data = Map<String, dynamic>.from(
        await _client
                .rpc('sortear_lampara', params: {'p_play_id': playId})
                // Con mala señal no se demora el arranque del juego.
                .timeout(Red.instancia.espera)
            as Map,
      );
      return data['lampara'] == true;
    } on Object catch (error) {
      debugPrint('Lamparita: sin sorteo ($error)');
      return false;
    }
  }
}
