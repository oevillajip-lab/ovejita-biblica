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
    _programarReintento();
    _ajustarLatido();
  }

  /// Sin conexión, cada cuánto se vuelve a probar en segundo plano: sin red
  /// se mira seguido (no sale del teléfono); con señal mala, cada
  /// [Red.reintento] (5 min de fábrica), sin molestar al jugador.
  void _programarReintento() {
    final cada = Red.instancia.estado == EstadoRed.sin
        ? Red.mirarSiVolvio
        : Red.instancia.reintento;
    if (_reconnect != null && _cadaReintento == cada) return;
    _reconnect?.cancel();
    _cadaReintento = cada;
    _reconnect = Timer.periodic(cada, (_) => unawaited(checkConnection()));
  }

  /// Una consulta al servidor no llegó a tiempo (se cortó la señal en medio
  /// del juego): se mide la conexión una sola vez por detrás y, si no hay,
  /// la app pasa a sin conexión. Ya sin conexión no hace nada (el reintento
  /// de fondo se ocupa).
  void senalDudosa() {
    if (_offline || _midiendo) return;
    _midiendo = true;
    unawaited(checkConnection().whenComplete(() => _midiendo = false));
  }

  /// ¿Hay conexión? Si la app se cree sin ella, prueba una vez de verdad
  /// antes de decir que no (nunca «sin conexión» con internet funcionando).
  Future<bool> enLinea() async {
    if (_offline) await checkConnection();
    return !_offline;
  }

  /// Prueba la conexión; si volvió, manda lo pendiente y actualiza todo.
  /// Sin red no sale del teléfono, y con señal mala espera como mucho
  /// [Red.espera].
  Future<void> checkConnection() async {
    if (await Red.instancia.medir(_client) != EstadoRed.buena) {
      _goOffline();
      return;
    }
    _reconnect?.cancel();
    _reconnect = null;
    _cadaReintento = null;
    final wasOffline = _offline || _stage == AppStage.sinConexion;
    _offline = false;
    _ajustarLatido();
    if (_mainCharacter == null) {
      if (_stage == AppStage.sinConexion) {
        _setStage(AppStage.loading);
      }
      await Recursos.instance.actualizar();
      await Future.wait([
        sinFrenar(Personajes.load(), 'conexion.personajes'),
        sinFrenar(JuegosDatos.load(), 'conexion.juegos_datos'),
        sinFrenar(Reacciones.load(), 'conexion.reacciones'),
      ]);
      try {
        _mainCharacter = await _characters
            .load(config.mainCharacterId)
            .timeout(Red.instancia.espera);
      } catch (fallo, pila) {
        Errores.anotar(fallo, pila, 'conexion.personaje');
      }
      if (_stage == AppStage.loading || _stage == AppStage.sinConexion) {
        await start();
        return;
      }
      _avisar();
    }
    unawaited(Recursos.instance.actualizar());
    await syncPending();
    // Lo que se marcó sin conexión (leído, borrado, hecho).
    await ColaAcciones.vaciar(client, auth.currentUser?.id);
    // Con cada conexión, las preguntas jugadas se cambian por nuevas.
    unawaited(renovarPreguntasGuardadas());
    await _enviarMarcasPendientes();
    await _enviarHistoriasPendientes();
    await EstudioBiblia.instancia.enviarPendientes();
    if (wasOffline) await _refresh();
  }

  Future<void> _countPending() async {
    final user = auth.currentUser;
    // Lo que da premio al mandarse (una comida sin conexión no es premio).
    _pending = user == null
        ? 0
        : (await PartidasPendientes.load(user.id))
              .where((p) => p.kind != 'comida')
              .length;
    _avisar();
  }

  Future<void> _addPending(PartidaPendiente p) async {
    final user = auth.currentUser;
    if (user == null) return;
    await PartidasPendientes.add(user.id, p);
    await _countPending();
  }

  /// Manda al servidor las partidas guardadas. Una sola a la vez: si cae otra
  /// partida mientras se manda, sale apenas termine.
  Future<void> syncPending() async {
    if (_sincronizando) {
      _otraVez = true;
      return;
    }
    _sincronizando = true;
    try {
      await _enviarPendientes();
    } finally {
      _sincronizando = false;
    }
    if (_otraVez) {
      _otraVez = false;
      await syncPending();
    }
  }

  Future<void> _enviarPendientes() async {
    final user = auth.currentUser;
    if (user == null) return;
    // Lo anotado hasta acá se manda; lo que siga va en un tramo nuevo.
    final tramo = _tramo;
    if (tramo != null) {
      _tramo = null;
      _playStarted[tramo.playId] = DateTime.now();
    }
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
      final recibidas = {for (final r in results) r['id'] as String};
      var partidas = 0, steps = 0, espigas = 0, talentos = 0, lamps = 0;
      // El puntaje que no llegó a anotarse y las comidas no son partidas ni
      // traen premios.
      final sinPremio = {
        for (final p in list)
          if (p.kind == 'puntaje' ||
              p.kind == 'comida' ||
              _silenciosas.contains(p.id))
            p.id,
      };
      for (final r in results) {
        if (r['ok'] != true || sinPremio.contains(r['id'])) continue;
        partidas++;
        final res = Map<String, dynamic>.from(r['result'] as Map? ?? {});
        int n(String k) => (res[k] as num?)?.toInt() ?? 0;
        steps += n('steps_awarded');
        espigas += n('espigas_awarded');
        talentos += n('talentos_awarded');
        lamps += n('lamps_awarded');
      }
      _silenciosas.removeAll(recibidas);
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

  /// Guarda una partida terminada para mandarla por detrás: sin pasar a «sin
  /// conexión», sin avisos y sin esperar al servidor. Lo ganado ya se mostró
  /// en el teléfono, así que al llegar no se festeja otra vez.
  Future<void> _guardarPendienteEnSilencio(
    int playId,
    String kind,
    Map<String, dynamic> data,
  ) async {
    final started =
        _playStarted.remove(playId) ??
        DateTime.now().subtract(const Duration(minutes: 1));
    _playKind.remove(playId);
    final partida = PartidaPendiente(
      id: PartidaPendiente.newId(),
      kind: kind,
      startedAt: started,
      finishedAt: DateTime.now(),
      // Si empezó con conexión, el servidor termina esa misma partida.
      data: {...data, if (playId > 0) 'play_id': playId},
    );
    _silenciosas.add(partida.id);
    await _addPending(partida);
    unawaited(syncPending());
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
