// Estado general: entrar, perfil, crear personaje, cerrar sesión y borrar cuenta.
part of '../app_state.dart';

extension AppStateSesion on AppState {
  /// Entra al juego. Con [sinConexion] (sin red o con señal mala, ver
  /// [Red]) no consulta nada: entra con lo guardado en el teléfono y vuelve
  /// a probar en segundo plano.
  Future<void> start({bool sinConexion = false}) async {
    _lifecycle ??= AppLifecycleListener(
      onResume: () {
        _enPrimerPlano = true;
        _ajustarLatido();
        unawaited(checkConnection());
      },
      onPause: () {
        _enPrimerPlano = false;
        _ajustarLatido();
      },
    );

    await _authSubscription?.cancel();
    _authSubscription = auth.onAuthStateChange.listen((state) {
      // Sin conexión la sesión guardada no se vuelve a pedir al servidor:
      // al volver la señal, checkConnection actualiza todo.
      if (_offline && state.event == AuthChangeEvent.initialSession) return;
      if (state.event == AuthChangeEvent.signedIn ||
          state.event == AuthChangeEvent.signedOut ||
          state.event == AuthChangeEvent.initialSession) {
        _refresh();
      }
    });

    final user = auth.currentUser;
    if (sinConexion && user != null) {
      // Sin consultar nada: entra con la copia del teléfono. Solo si nunca
      // se guardó nada se intenta traer el personaje principal.
      await _enterOffline(user.id);
      if (_stage == AppStage.sinConexion) await _cargarPersonajePrincipal();
      return;
    }
    await _cargarPersonajePrincipal();
    await _refresh();
  }

  Future<void> _cargarPersonajePrincipal() async {
    try {
      _mainCharacter = await _characters
          .load(config.mainCharacterId)
          .timeout(Red.instancia.espera);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.start');
      // Seguimos igual: si hay copia guardada en el teléfono, _refresh() /
      // _enterOffline() dejarán entrar sin quedar bloqueado.
    }
  }

  Future<void> _refresh() async {
    final user = auth.currentUser;
    if (user == null) {
      _profile = null;
      _mascot = null;
      _setStage(AppStage.signedOut);
      return;
    }
    // Errores que quedaron anotados (incluso antes de entrar): se mandan.
    unawaited(Errores.enviar());

    try {
      final res = await Future.wait<Object?>([
        _profiles.fetch(user.id),
        _mascots.fetch(user.id),
      ]).timeout(Red.instancia.espera);

      _profile = res[0] as PlayerProfile?;
      _mascot = res[1] as Mascot?;
      _error = null;
      _offline = false;
      unawaited(
        SesionGuardada.merge(user.id, {
          'perfil': _profile?.toRow(),
          'ovejita': _mascot?.toCacheRow(),
        }),
      );
      _setStage(
        _profile != null && _mascot != null
            ? AppStage.ready
            : AppStage.onboarding,
      );
      unawaited(loadWallet());
      // El teléfono, para el informe de rendimiento de los juegos.
      unawaited(Equipo.anotar(_client));
      // Preguntas para jugar sin conexión (cifradas en el teléfono).
      PreguntasGuardadas.instancia.edad = _profile?.ageGroup.dbValue;
      unawaited(
        PreguntasGuardadas.instancia.cargar().then(
          (_) => renovarPreguntasGuardadas(),
        ),
      );
      unawaited(cargarCapitulosLeidos());
      unawaited(cargarHistoriasVistas());
      unawaited(_countPending().then((_) => syncPending()));
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app_state.refresh');
      await _enterOffline(user.id);
    }
  }

  /// Sin conexión: entra con la última copia guardada. Si nunca se guardó
  /// nada (primera vez), muestra el aviso para conectarse.
  Future<void> _enterOffline(String userId) async {
    _goOffline();
    unawaited(PreguntasGuardadas.instancia.cargar());
    final saved = await SesionGuardada.load(userId);
    final perfil = saved?['perfil'];
    final ovejita = saved?['ovejita'];
    if (perfil is! Map || ovejita is! Map) {
      _setStage(AppStage.sinConexion);
      return;
    }
    _profile = PlayerProfile.fromRow(Map<String, dynamic>.from(perfil));
    PreguntasGuardadas.instancia.edad = _profile?.ageGroup.dbValue;
    _mascot = Mascot.fromRow(Map<String, dynamic>.from(ovejita));
    final save = saved?['save'];
    if (save is Map) _applySave(Map<String, dynamic>.from(save));
    // Después del último dato del servidor: lo gastado sin conexión.
    _lamparas.restaurar(saved?['lamparas']);
    final acc = saved?['accesorios'];
    if (acc is Map) _applyAccessories(Map<String, dynamic>.from(acc));
    final leidos = saved?['leidos:$_partida'];
    if (leidos is List) _capitulosLeidos = leidos.cast<String>().toSet();
    final historias = saved?['historias:$_partida'];
    if (historias is List) {
      StoryCatalog.ponerVistas(historias.cast<String>().toSet());
    }
    final mg = saved?['minijuegos'];
    if (mg is Map) _applyMinigames(Map<String, dynamic>.from(mg));
    await _countPending();
    _setStage(AppStage.ready);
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
    final edadAntes = PreguntasGuardadas.instancia.edad;
    _profile = await _profiles.fetch(user.id);
    _avisar();
    // Otra edad: las preguntas guardadas tienen que ser de esa edad.
    final edad = _profile?.ageGroup.dbValue;
    PreguntasGuardadas.instancia.edad = edad;
    if (edad != edadAntes && !offline) {
      unawaited(PreguntasGuardadas.instancia.renovar(_client, forzar: true));
    }
    // Niños y mayores tienen cada uno su partida (con su Biblia e historias).
    await loadWallet();
    await cargarCapitulosLeidos();
    await cargarHistoriasVistas();
  }

  /// Guarda los cambios del perfil: nombre del jugador, color del ícono y
  /// nombre de la ovejita.
  Future<void> updateProfile({String? avatarColor, String? mascotName}) async {
    final user = auth.currentUser;
    if (user == null) return;
    if (avatarColor != null) {
      _profile = await _profiles.updateEditable(
        userId: user.id,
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
    _avisar();
  }

  /// Falta algo que ahora es obligatorio: nombre de jugador, nombre de la
  /// ovejita o cumpleaños (solo se pide con conexión).
  bool get perfilIncompleto {
    final p = _profile;
    if (offline || p == null) return false;
    return (p.displayName ?? '').trim().isEmpty ||
        (_mascot?.name ?? '').trim().isEmpty ||
        !p.tieneCumple;
  }

  /// Problema con el nombre de la ovejita (palabras feas) o null si sirve.
  /// Sin conexión no frena: el servidor igual lo cambia por «Ovi» al guardar.
  Future<String?> problemaNombreOvejita(String nombre) async {
    try {
      final r = await _client.rpc<dynamic>(
        'nombre_limpio',
        params: {'p_nombre': nombre.trim()},
      );
      if (r is Map && r['ok'] == false) {
        return MensajesServidor.de(
          '${r['reason']}',
          Interfaz.t(
            'app_state.sesion.ese_nombre_no_se_puede_usar',
            'Ese nombre no se puede usar. Elige uno bonito.',
          ),
        );
      }
    } on Object catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'sesion.problemaNombreOvejita');
    }
    return null;
  }

  /// ¿El nombre está libre? {libre, reason, sugerencias}.
  Future<Map<String, dynamic>> comprobarNombre(String nombre) async {
    final r = await _client.rpc<dynamic>(
      'nombre_disponible',
      params: {'p_nombre': nombre},
    );
    return r is Map ? Map<String, dynamic>.from(r) : const {};
  }

  /// Cambia el nombre de jugador (el servidor revisa que sea válido y
  /// único). {ok} o {ok: false, reason, sugerencias}.
  Future<Map<String, dynamic>> cambiarNombre(String nombre) async {
    final r = await _client.rpc<dynamic>(
      'cambiar_nombre',
      params: {'p_nombre': nombre},
    );
    final datos = r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
    if (datos['ok'] == true) await _recargarPerfil();
    return datos;
  }

  /// Guarda el cumpleaños (día y mes). {ok} o {ok: false, reason}.
  Future<Map<String, dynamic>> guardarCumple(int dia, int mes) async {
    final r = await _client.rpc<dynamic>(
      'guardar_cumple',
      params: {'p_dia': dia, 'p_mes': mes},
    );
    final datos = r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
    if (datos['ok'] == true) await _recargarPerfil();
    return datos;
  }

  /// ¿Hoy cumple? Si toca, trae el regalo (una vez por año).
  Future<Map<String, dynamic>> cumpleHoy() async {
    final r = await _client.rpc<dynamic>('cumple_hoy');
    final datos = r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
    if (datos['regalo'] != null) applyTotals(datos);
    return datos;
  }

  Future<void> _recargarPerfil() async {
    final user = auth.currentUser;
    if (user == null) return;
    _profile = await _profiles.fetch(user.id) ?? _profile;
    _avisar();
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
    _avisar();
  }

  /// Antes de cerrar sesión: intenta mandar lo jugado o leído sin conexión.
  /// Devuelve cuántas cosas quedaron sin enviar (0 si se mandó todo).
  Future<int> enviarAntesDeSalir() async {
    final user = auth.currentUser;
    if (user == null) return 0;
    await syncPending();
    await _enviarMarcasPendientes();
    await _enviarHistoriasPendientes();
    await EstudioBiblia.instancia.enviarPendientes();
    final partidas = await PartidasPendientes.load(user.id);
    return partidas.length +
        _marcasPendientes.length +
        _historiasPendientes.length +
        EstudioBiblia.instancia.sinEnviar;
  }

  /// Cierra la sesión y deja el teléfono limpio: borra lo de esta cuenta
  /// (copia sin conexión y partidas sin enviar) y los ajustes vuelven a
  /// como vienen. Los dibujos y sonidos del juego quedan (son de todos).
  Future<void> cerrarSesion() async {
    final user = auth.currentUser;
    await auth.signOut();
    await _limpiarTelefono(user?.id);
  }

  /// Borra la cuenta en el servidor y lo suyo del teléfono.
  Future<void> borrarCuenta() async {
    final user = auth.currentUser;
    await auth.deleteAccount();
    await _limpiarTelefono(user?.id);
  }

  Future<void> _limpiarTelefono(String? userId) async {
    _marcasPendientes.clear();
    _historiasPendientes.clear();
    StoryCatalog.ponerVistas(const {});
    if (userId != null) {
      await PartidasPendientes.borrar(userId);
      await SesionGuardada.borrar(userId);
      await CopiaLocal.borrar(userId);
      await EstudioBiblia.borrar(userId);
    }
    await preferences.reiniciar();
  }

  void leaveCover() {
    _coverDone = true;
    _avisar();
  }

  void backToCover() {
    _coverDone = false;
    _avisar();
  }
}
