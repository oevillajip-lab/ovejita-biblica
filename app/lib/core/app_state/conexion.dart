// Estado general: conexión con el servidor y partidas jugadas sin internet.
part of '../app_state.dart';

extension AppStateConexion on AppState {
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
    _latido = Timer.periodic(AppState._cadaLatido, (_) => unawaited(_latir()));
  }

  /// Un latido. Si falla se comprueba la conexión: sin internet la app pasa
  /// a modo sin conexión y el latido se apaga solo.
  Future<void> _latir() async {
    try {
      // Con la versión instalada: el panel ve quién tiene cuál.
      final version = await UpdateService.installedVersion();
      await _client
          .rpc<dynamic>('ping_presence', params: {'p_version': version})
          .timeout(const Duration(seconds: 5));
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.latir');
      await checkConnection();
    }
  }

  void _goOffline() {
    if (!_offline) {
      _offline = true;
      _avisar();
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
      await _client.rpc('get_app_release').timeout(const Duration(seconds: 4));
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.checkConnection');
      _goOffline();
      return;
    }
    _reconnect?.cancel();
    _reconnect = null;
    final wasOffline = _offline || _stage == AppStage.sinConexion;
    _offline = false;
    _ajustarLatido();
    if (_mainCharacter == null) {
      if (_stage == AppStage.sinConexion) {
        _setStage(AppStage.loading);
      }
      await Recursos.instance.actualizar();
      await Future.wait([
        Personajes.load().catchError((_) {}),
        JuegosDatos.load().catchError((_) {}),
        Reacciones.load().catchError((_) {}),
      ]);
      try {
        _mainCharacter = await _characters
            .load(config.mainCharacterId)
            .timeout(const Duration(seconds: 4));
      } catch (_) {}
      if (_stage == AppStage.loading || _stage == AppStage.sinConexion) {
        await start();
        return;
      }
      _avisar();
    }
    unawaited(Recursos.instance.actualizar());
    await syncPending();
    await _enviarMarcasPendientes();
    await _enviarHistoriasPendientes();
    await EstudioBiblia.instancia.enviarPendientes();
    if (wasOffline) await _refresh();
  }

  Future<void> _countPending() async {
    final user = auth.currentUser;
    _pending = user == null
        ? 0
        : (await PartidasPendientes.load(user.id)).length;
    _avisar();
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
        await _client
                .rpc(
                  'sync_offline',
                  params: {
                    'p_events': [for (final p in list) p.toJson()],
                    'p_wallet': {'espigas': _espigas, 'talentos': _talentos},
                  },
                )
                .timeout(const Duration(seconds: 8))
            as Map,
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
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.syncPending');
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
}
