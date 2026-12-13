// Jugadores: cargar, buscar, pedir amistad, responder y desafiar.
part of '../players_screen.dart';

extension _JugadoresAcciones on _PlayersScreenState {
  Future<void> _verMensajes() async {
    await Navigator.of(context).push(
      RutaServidor<void>(builder: (_) => const MensajesScreen(rebano: false)),
    );
    if (mounted) await _contarMensajes();
  }

  Future<void> _buscarJugador() async {
    final texto = _buscar.text.trim();
    FocusScope.of(context).unfocus();
    if (texto.length < 2) {
      _say(
        Interfaz.t(
          'players.acciones.escribe_al_menos_2_letras_o',
          'Escribe al menos 2 letras o el código (#OVI-...).',
        ),
      );
      return;
    }
    _redibujar(() => _buscando = true);
    try {
      final rows = await AppScope.of(context).client
          .rpc<List<dynamic>>('buscar_jugadores', params: {'p_texto': texto});
      if (!mounted) return;
      _redibujar(() {
        _buscado = texto;
        _encontrados = [
          for (final r in rows) _Player(Map<String, dynamic>.from(r as Map)),
        ];
      });
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'players_screen.buscarJugador');
      _say(
        Interfaz.t(
          'players.acciones.no_se_pudo_buscar_revisa_tu',
          'No se pudo buscar. Revisa tu conexión.',
        ),
      );
    }
    if (mounted) _redibujar(() => _buscando = false);
  }

  /// Del servidor o, sin conexión, la última copia guardada.
  Future<_Data?> _load() async {
    final state = AppScope.of(context);
    final players = await CopiaLocal.traer(
      state,
      'jugadores',
      () => state.client.rpc<List<dynamic>>('list_players'),
    );
    if (players == null) return null;
    final playerRows = players.datos as List? ?? const [];
    var desafios = const <String, EstadoDesafio>{};
    var esperas = const <String, DateTime>{};
    if (!players.guardada) {
      try {
        desafios = await DesafioRepository(state.client).estados();
        final envios = await state.client.rpc<dynamic>('mis_envios');
        esperas = {
          for (final r
              in ((envios is Map ? envios['rechazos'] : null) as List? ??
                  const []))
            if (r is Map && r['tipo'] == 'amistad')
              '${r['pid']}': ?DateTime.tryParse('${r['hasta']}')?.toLocal(),
        };
      } catch (fallo, pila) {
        Errores.anotar(fallo, pila, 'players_screen.load');
        // Sin esas listas los botones quedan como siempre; el servidor igual
        // no deja repetir el desafío ni la solicitud.
      }
    }
    return _Data(
      [
        for (final r in playerRows)
          _Player(
            Map<String, dynamic>.from(r as Map),
            guardada: players.guardada,
          ),
      ],
      guardada: players.guardada,
      desafios: desafios,
      esperas: esperas,
    );
  }

  void _say(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          text,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  Future<void> _act(_Player p, Future<void> Function() run) async {
    final id = p.pid;
    if (id == null || _busy.contains(id)) return;
    _redibujar(() => _busy.add(id));
    try {
      await run();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'players_screen.act');
      _say(
        Interfaz.t(
          'players.acciones.no_se_pudo_revisa_tu_conexion',
          'No se pudo. Revisa tu conexión.',
        ),
      );
    }
    if (mounted) _redibujar(() => _busy.remove(id));
  }

  Future<void> _request(_Player p) => _act(p, () async {
    final r = await AppScope.of(context).client
        .rpc<dynamic>('send_friend_request', params: {'p_to': p.pid});
    if (r is Map && r['ok'] != true) {
      final reason = r['reason'] as String?;
      _say(
        MensajesServidor.de(reason, switch (reason) {
          'limite_dia' => Interfaz.t(
            'players.acciones.ya_mandaste_muchas_solicitudes_hoy_vuelve',
            'Ya mandaste muchas solicitudes hoy. Vuelve a intentar mañana.',
          ),
          'rechazo' => Interfaz.t(
            'players.acciones.no_acepto_tu_solicitud_podras_volver',
            'No aceptó tu solicitud. Podrás volver a pedirla más tarde.',
          ),
          _ => Interfaz.t(
            'players.acciones.no_se_pudo_enviar_la_solicitud',
            'No se pudo enviar la solicitud.',
          ),
        }),
      );
      if (reason == 'rechazo') {
        final hasta = DateTime.tryParse('${r['libre_desde']}')?.toLocal();
        final pid = p.pid;
        if (hasta != null && pid != null) {
          _redibujar(() => _esperas = {..._esperas, pid: hasta});
        }
      }
      return;
    }
    final friend = (r is Map ? r['friend'] : null) as String?;
    _redibujar(() => p.friend = friend ?? 'sent');
    // Solo se avisa si la solicitud es nueva (nunca dos avisos iguales).
    if (r is Map && r['nuevo'] == true) {
      unawaited(
        PushService.notify(
          p.friend == 'friends' ? 'friend_accepted' : 'friend_request',
          {'to': p.pid},
        ),
      );
    }
    _say(
      p.friend == 'friends'
          ? Interfaz.t(
              'players.acciones.ahora_son_amigos',
              '¡Ahora son amigos!',
            )
          : Interfaz.f(
              'players.acciones.solicitud_enviada_a',
              'Solicitud enviada a {1}',
              [p.name],
            ),
    );
  });

  /// Retira una solicitud que mandé (al otro se le borra el aviso).
  Future<void> _cancelarSolicitud(_Player p) => _act(p, () async {
    final r = await AppScope.of(context).client
        .rpc<dynamic>('cancelar_solicitud', params: {'p_to': p.pid});
    if (r is Map && r['ok'] == true) {
      _redibujar(() => p.friend = 'none');
      _say(
        Interfaz.t(
          'players.acciones.solicitud_cancelada',
          'Solicitud cancelada',
        ),
      );
    }
  });

  Future<void> _respond(_Player p, bool accept) => _act(p, () async {
    await AppScope.of(context).client.rpc<dynamic>(
      'respond_friend_request',
      params: {'p_from': p.pid, 'p_accept': accept},
    );
    _redibujar(() => p.friend = accept ? 'friends' : 'none');
    Pendientes.instancia.amistadRespondida();
    if (accept) {
      unawaited(PushService.notify('friend_accepted', {'to': p.pid}));
    }
  });

  /// Desafío nuevo (Trivia o ¡A girar!) a un amigo.
  Future<void> _challenge(_Player p) async {
    final id = p.pid;
    if (id == null) return;
    await desafiarDesdeAmigos(context, id);
    if (mounted) await _reload();
  }

  /// Revancha del desafío que me hizo (el mismo juego).
  Future<void> _revancha(_Player p, JuegoDesafio juego) async {
    final id = p.pid;
    if (id == null) return;
    await pedirRevancha(context, id, juego);
    if (mounted) await _reload();
  }

  /// Abre el perfil del jugador; con las flechas se recorre toda la lista
  /// (o los resultados de la búsqueda).
  void _perfil(_Player p) {
    final encontrados = _encontrados;
    final lista = encontrados != null && encontrados.contains(p)
        ? encontrados
        : _orden;
    final ids = [for (final x in lista) ?x.pid];
    final i = ids.indexOf(p.pid ?? '');
    if (i < 0) return;
    unawaited(
      Navigator.of(context).push(
        RutaServidor<void>(
          builder: (_) => PerfilJugadorScreen(jugadores: ids, inicial: i),
        ),
      ),
    );
  }
}
