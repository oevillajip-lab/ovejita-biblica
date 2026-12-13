// Jugadores: pestañas, lista de amigos, de jugadores, buscador y cada fila.
part of '../players_screen.dart';

extension _JugadoresVistas on _PlayersScreenState {
  /// Pestañas: dos botones con su contador, como las del álbum.
  Widget _tabs(int friends, int others) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
    child: Row(
      children: [
        Expanded(
          child: _tabButton(
            0,
            Interfaz.t('players.vistas.amigos', 'Amigos'),
            friends,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _tabButton(
            1,
            Interfaz.t('players.vistas.jugadores', 'Jugadores'),
            others,
          ),
        ),
      ],
    ),
  );

  Widget _tabButton(int index, String name, int count) {
    final e = _estilo;
    final chosen = _tab == index;
    final letter = chosen ? e.sobreAcento : e.texto;
    return Material(
      color: chosen ? e.acento(index) : e.hoja,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: e.ninos
              ? PlayfulColors.outline
              : (chosen ? AppColors.gold : AppColors.goldSoft),
          width: e.ninos ? 2.5 : 1.5,
        ),
      ),
      child: BotonServidor(
        id: 'players.vistas.toque_toque',
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _redibujar(() => _tab = index),
          child: SizedBox(
            height: 58,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: letter,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: letter,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _friendsTab(
    List<_Player> requests,
    List<_Player> friends,
    bool guardada,
  ) {
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
        children: [
          if (guardada) _offlineNotice(),
          // Lo primero: quién me pidió amistad, con Aceptar / Rechazar a la
          // vista (al tocar la notificación se llega directo acá).
          if (requests.isNotEmpty) ...[
            _title(
              Interfaz.t(
                'players.vistas.solicitudes_de_amistad',
                'Solicitudes de amistad',
              ),
            ),
            for (final p in requests) _row(p),
          ],
          // Mensajes de amigos (con el numerito de los nuevos).
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                SobreBoton(cuenta: _sinLeer, onTap: _verMensajes, size: 46),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _sinLeer > 0
                        ? '$_sinLeer ${_sinLeer == 1 ? 'mensaje nuevo' : 'mensajes nuevos'}'
                        : Interfaz.t(
                            'players.vistas.mensajes_de_tus_amigos',
                            'Mensajes de tus amigos',
                          ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: TextoFondo.fuerte(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Lo que mandé y sigue esperando respuesta (se puede cancelar).
          if (_orden.any((p) => p.friend == 'sent')) ...[
            _title(
              Interfaz.t(
                'players.vistas.solicitudes_enviadas',
                'Solicitudes enviadas',
              ),
            ),
            for (final p in _orden.where((p) => p.friend == 'sent')) _row(p),
          ],
          // Los desafíos van en su propia pestaña (Desafíos), no aquí.
          _title(
            friends.isEmpty
                ? Interfaz.t('players.vistas.mis_amigos', 'Mis amigos')
                : Interfaz.f(
                    'players.vistas.mis_amigos_2',
                    'Mis amigos ({1})',
                    [friends.length],
                  ),
          ),
          if (friends.isEmpty)
            _hint(
              Interfaz.t(
                'players.vistas.todavia_no_tienes_amigos_en_la',
                'Todavía no tienes amigos. En la pestaña «Jugadores» toca «Agregar» para enviar una solicitud, o búscalos por su código de jugador. A tus amigos puedes desafiarlos en Trivia y en ¡A girar!.',
              ),
            ),
          for (final p in friends) _row(p),
        ],
      ),
    );
  }

  Widget _playersTab(List<_Player> others, int today, bool guardada) {
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
        children: [
          if (guardada) _offlineNotice(),
          if (!guardada) _buscador(),
          if (_encontrados case final encontrados?) ...[
            _title(
              Interfaz.f(
                'players.vistas.resultados_para',
                'Resultados para «{1}»',
                [_buscado],
              ),
            ),
            if (encontrados.isEmpty)
              _hint(
                Interfaz.t(
                  'players.vistas.no_encontramos_a_nadie_con_ese',
                  'No encontramos a nadie con ese código o nombre en tu grupo de edad.',
                ),
              ),
            for (final p in encontrados) _row(p),
            const SizedBox(height: 4),
            AppButton(
              id: 'players.vistas.ver_todos_los_jugadores',
              label: Interfaz.t(
                'players.vistas.ver_todos_los_jugadores_2',
                'Ver todos los jugadores',
              ),
              color: PlayfulColors.blue,
              compact: true,
              onPressed: _verTodos,
            ),
          ] else ...[
            _title(
              Interfaz.f(
                'players.vistas.todos_los_jugadores_hoy',
                'Todos los jugadores · {1} {2} hoy',
                [today, today == 1 ? 'activo' : 'activos'],
              ),
            ),
            if (others.isEmpty)
              _hint(
                Interfaz.t(
                  'players.vistas.por_ahora_no_hay_otros_jugadores',
                  'Por ahora no hay otros jugadores para agregar.',
                ),
              ),
            for (final p in others) _row(p),
          ],
        ],
      ),
    );
  }

  /// Caja para buscar por código (#OVI-XXXX) o por nombre.
  Widget _buscador() {
    final e = _estilo;
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: e.borde, width: e.anchoBorde),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _buscar,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _buscarJugador(),
              style: TextStyle(color: e.texto, fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                hintText: Interfaz.t(
                  'players.vistas.codigo_ovi_o_nombre',
                  'Código #OVI-... o nombre',
                ),
                hintStyle: TextStyle(color: AppColors.textSecondary),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                border: borde,
                enabledBorder: borde,
                focusedBorder: borde.copyWith(
                  borderSide: BorderSide(
                    color: e.bordeDestacada,
                    width: e.anchoDestacada,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          _buscando
              ? const SizedBox(
                  width: 120,
                  child: Center(
                    child: SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                  ),
                )
              : _action(
                  'players.vistas.buscar',
                  Interfaz.t('players.vistas.buscar_texto', 'Buscar'),
                  PlayfulColors.green,
                  _buscarJugador,
                ),
        ],
      ),
    );
  }

  /// Sin conexión: lo que se ve es la copia guardada.
  Widget _offlineNotice() => Padding(
    padding: EdgeInsets.only(bottom: 4),
    child: CopiaGuardadaAviso(
      texto: Interfaz.t(
        'players.vistas.sin_conexion_ves_la_ultima_l',
        'Sin conexión: ves la última lista guardada. Para agregar amigos o desafiarlos hace falta internet.',
      ),
    ),
  );

  /// Título de sección: el texto de escena de inicio («MODOS DE JUEGO» en
  /// niños, «Modos de juego» en el normal).
  Widget _title(String text) {
    final playful = _estilo.ninos;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
      child: SizedBox(
        width: double.infinity,
        child: SceneText(
          playful ? text.toUpperCase() : text,
          fontSize: playful ? 22 : 18,
          letterSpacing: playful ? 1.5 : 0.3,
          textAlign: playful ? TextAlign.center : TextAlign.start,
        ),
      ),
    );
  }

  Widget _hint(String text) {
    final e = _estilo;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _box(e),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: e.texto,
        ),
      ),
    );
  }

  Widget _message(String text) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: SceneText(text, fontSize: 18),
    ),
  );

  Widget _row(_Player p) {
    final e = _estilo;
    final busy = p.pid != null && _busy.contains(p.pid);
    Widget? action;
    if (busy) {
      action = const SizedBox(
        width: 26,
        height: 26,
        child: CircularProgressIndicator(strokeWidth: 3),
      );
    } else {
      switch (p.friend) {
        case 'none':
          final espera = _esperas[p.pid];
          action = espera != null && espera.isAfter(DateTime.now())
              ? _action(
                  'players.vistas.agregar_espera',
                  '${Interfaz.t('players.vistas.agregar_texto', 'Agregar')} ${_falta(espera)}',
                  PlayfulColors.blue,
                  null,
                )
              : _action(
                  'players.vistas.agregar',
                  Interfaz.t('players.vistas.agregar_texto', 'Agregar'),
                  PlayfulColors.blue,
                  () => _request(p),
                );
        case 'sent':
          action = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                Interfaz.t(
                  'players.vistas.solicitud_enviada',
                  'Solicitud enviada',
                ),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              _action(
                'players.vistas.cancelar_solicitud',
                Interfaz.t(
                  'players.vistas.cancelar_solicitud_texto',
                  'Cancelar solicitud',
                ),
                Colors.white,
                () => _cancelarSolicitud(p),
              ),
            ],
          );
        case 'received':
          action = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _action(
                'players.vistas.aceptar',
                Interfaz.t('players.vistas.aceptar_texto', 'Aceptar'),
                PlayfulColors.green,
                () => _respond(p, true),
              ),
              const SizedBox(height: 6),
              _action(
                'players.vistas.rechazar',
                Interfaz.t('players.vistas.rechazar_texto', 'Rechazar'),
                PlayfulColors.red,
                () => _respond(p, false),
              ),
            ],
          );
        case 'friends':
          // Desafiar y, abajo, mandarle un mensaje (así el nombre no se
          // achica).
          action = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _botonDesafiar(p),
              const SizedBox(height: 6),
              _action(
                'players.vistas.mensaje',
                Interfaz.t('players.vistas.mensaje_texto', 'Mensaje'),
                PlayfulColors.blue,
                () => mandarFrase(context, para: p.pid, paraNombre: p.name),
              ),
            ],
          );
      }
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: _box(
          e,
          highlight: p.me || (p.pid != null && p.pid == widget.solicitud),
        ),
        child: Row(
          children: [
            BotonServidor(
              id: 'players.vistas.toque_toque_2',
              child: GestureDetector(
                onTap: () => _perfil(p),
                child: PlayerAvatar(
                  characterId: p.character,
                  colorId: p.color,
                  size: 48,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.me
                        ? Interfaz.f('players.vistas.tu', '{1} (tú)', [p.name])
                        : p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: e.texto,
                    ),
                  ),
                  Text(
                    Interfaz.f(
                      'players.vistas.nivel_paradas',
                      'Nivel {1} · {2} paradas',
                      [p.level, p.stops],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  // Su división y sus perlas.
                  Row(
                    children: [
                      Insignia(Liga.dePerlas(p.perlas), size: 24),
                      const SizedBox(width: 6),
                      PerlaCuenta(p.perlas, size: 18, color: e.texto),
                    ],
                  ),
                  const SizedBox(height: 2),
                  _presence(p, e),
                ],
              ),
            ),
            if (action != null) ...[const SizedBox(width: 10), action],
          ],
        ),
      ),
    );
  }

  /// Led y texto pequeño: encendido con «En línea» si tiene el juego
  /// abierto; apagado con «Desconectado» si no. El texto se achica con
  /// puntos suspensivos antes que meterse debajo del botón.
  Widget _presence(_Player p, _Estilo e) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.online ? e.ledEncendido : e.ledApagado,
            border: Border.all(
              color: e.ninos
                  ? e.bordeLed
                  : (p.online ? AppColors.success : e.bordeLed),
              width: e.ninos ? 1.5 : 1,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            p.online
                ? Interfaz.t('players.vistas.en_linea', 'En línea')
                : Interfaz.t('players.vistas.desconectado', 'Desconectado'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: p.online ? e.texto : AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  /// Botón de las tarjetas: el botón del juego (de color con contorno en
  /// niños, blanco con borde dorado en el normal).
  /// [id]: nombre del botón para el servidor (interfaz.json → botones).
  Widget _action(String id, String label, Color color, VoidCallback? onTap) =>
      SizedBox(
        width: 120,
        child: AppButton(
          id: id,
          label: label,
          color: color,
          compact: true,
          onPressed: onTap,
        ),
      );

  /// «en 5 h» o «en 30 min» hasta [hora].
  String _falta(DateTime hora) {
    final m = hora.difference(DateTime.now()).inMinutes;
    return m < 60
        ? Interfaz.f('players.vistas.en_min', 'en {1} min', [m.clamp(1, 59)])
        : Interfaz.f('players.vistas.en_h', 'en {1} h', [(m / 60).ceil()]);
  }

  /// Desafiar: apagado mientras hay un desafío abierto con ese amigo o si
  /// hace poco jugaron (dice cuándo se puede de nuevo). Si me desafió y ya
  /// jugamos, «Revancha · 23:59».
  Widget _botonDesafiar(_Player p) {
    // Sin conexión no se desafía: el botón queda gris y explica por qué.
    if (AppScope.of(context).offline) {
      return _action(
        'players.vistas.desafiar_sin_conexion',
        Interfaz.t('players.vistas.desafiar_texto', 'Desafiar'),
        Colors.grey.shade400,
        () => unawaited(conConexionParaDesafiar(context)),
      );
    }
    final estado = _desafiosCon[p.pid];
    if (estado == null) {
      return _action(
        'players.vistas.desafiar',
        Interfaz.t('players.vistas.desafiar_texto', 'Desafiar'),
        PlayfulColors.orange,
        () => _challenge(p),
      );
    }
    final revancha = estado.revancha;
    if (revancha != null) {
      return BotonRevancha(
        hasta: estado.libre,
        onTap: () => _revancha(p, revancha),
      );
    }
    return _action(
      'players.vistas.desafio_en_espera',
      estado.etiqueta,
      PlayfulColors.orange,
      null,
    );
  }

  /// Tarjeta como las de misiones.
  BoxDecoration _box(_Estilo e, {bool highlight = false}) => BoxDecoration(
    color: highlight ? e.destacada : Colors.white,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(
      color: highlight ? e.bordeDestacada : e.borde,
      width: highlight ? e.anchoDestacada : e.anchoBorde,
    ),
  );
}
