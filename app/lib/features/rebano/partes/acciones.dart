// Rebaño: cargar, crear, unirse, invitar, salir y opciones.
part of '../rebano_screen.dart';

extension _RebanoAcciones on _RebanoScreenState {
  /// El ranking de rebaños (aparte de la liga personal).
  void _rankingRebanos() => unawaited(
    Navigator.of(context).push(
      RutaServidor<void>(
        builder: (_) => const RankingScreen(soloRebanos: true),
      ),
    ),
  );

  Future<void> _mensajes() async {
    await Navigator.of(context).push(
      RutaServidor<void>(builder: (_) => const MensajesScreen(rebano: true)),
    );
    if (mounted) await _contarMensajes();
  }

  Future<void> _responderPedido(Solicitud s, bool aceptar) async {
    final r = await _llamar('rebano_solicitud_responder', {
      'p_user': s.pid,
      'p_aceptar': aceptar,
    });
    if (r?['ok'] == true) Pendientes.instancia.solicitudRespondida();
    if (r?['ok'] == true && aceptar && mounted) {
      showGameToast(
        context,
        Interfaz.f(
          'rebano.acciones.ya_es_parte_del_rebano',
          '¡{1} ya es parte del rebaño!',
          [s.nombre],
        ),
      );
    }
  }

  Future<(DatosRebano, bool)?> _cargar() async {
    final app = AppScope.of(context);
    final c = await CopiaLocal.traer(
      app,
      'rebano',
      () => app.client.rpc<Object?>('rebano_mio'),
    );
    if (c == null) return null;
    if (!c.guardada) {
      try {
        _desafiosCon = await DesafioRepository(app.client).estados();
      } catch (fallo, pila) {
        Errores.anotar(fallo, pila, 'rebano_screen.cargar');
        // Sin esa lista los botones quedan como siempre; el servidor igual
        // no deja repetir el desafío.
      }
    }
    return (DatosRebano(c.datos), c.guardada);
  }

  /// Llama a una función del servidor y, si sale bien, recarga.
  Future<Map<String, dynamic>?> _llamar(
    String fn, [
    Map<String, dynamic>? params,
  ]) async {
    if (_ocupado) return null;
    _redibujar(() => _ocupado = true);
    Map<String, dynamic>? r;
    try {
      final res = await AppScope.of(context).client
          .rpc<dynamic>(fn, params: params);
      r = res is Map ? Map<String, dynamic>.from(res) : <String, dynamic>{};
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'rebano_screen.llamar');
      if (mounted) await mostrarAvisoConexion(context);
    }
    if (mounted) _redibujar(() => _ocupado = false);
    if (r != null && r['ok'] != true && mounted) {
      showGameToast(context, _RebanoScreenState._motivo('${r['reason']}'));
    }
    if (r != null && r['ok'] == true && mounted) await _recargar();
    return r;
  }

  Future<void> _crear() async {
    final nombre = await _pedirTexto(
      context,
      titulo: Interfaz.t(
        'rebano.acciones.nombre_de_tu_rebano',
        'Nombre de tu rebaño',
      ),
      pista: Interfaz.t(
        'rebano.acciones.por_ejemplo_los_del_jordan',
        'Por ejemplo: Los del Jordán',
      ),
      boton: Interfaz.t('rebano.acciones.crear_rebano', 'Crear rebaño'),
      largo: 24,
      aviso: Interfaz.t(
        'rebano.acciones.elegilo_bien_el_nombre_del_rebano',
        'Elegilo bien: el nombre del rebaño no se puede cambiar después. El código para invitar lo crea el juego y es único.',
      ),
    );
    if (nombre == null || !mounted) return;
    final seguro = await showGameDialog(
      context,
      title: Interfaz.f(
        'rebano.acciones.tu_rebano_se_llamara',
        '¿Tu rebaño se llamará «{1}»?',
        [nombre],
      ),
      message: Interfaz.t(
        'rebano.acciones.este_nombre_queda_para_siemp',
        'Este nombre queda para siempre.',
      ),
      confirmLabel: Interfaz.t('rebano.acciones.crear', 'Crear'),
      cancelLabel: Interfaz.t('rebano.acciones.cambiarlo', 'Cambiarlo'),
    );
    if (!seguro || !mounted) return;
    final r = await _llamar('rebano_crear', {'p_nombre': nombre});
    if (r?['ok'] == true && mounted) {
      showGameToast(
        context,
        Interfaz.f(
          'rebano.acciones.tu_rebano_ya_esta_listo',
          '¡Tu rebaño «{1}» ya está listo!',
          [nombre],
        ),
      );
    }
  }

  Future<void> _unirme() async {
    final codigo = await _pedirTexto(
      context,
      titulo: Interfaz.t(
        'rebano.acciones.codigo_del_rebano',
        'Código del rebaño',
      ),
      pista: '#REB-XXXX',
      boton: Interfaz.t('rebano.acciones.entrar', 'Entrar'),
      largo: 12,
    );
    if (codigo == null || !mounted) return;
    final r = await _llamar('rebano_unirse', {'p_codigo': codigo});
    if (r?['ok'] == true && mounted) {
      showGameToast(
        context,
        Interfaz.f('rebano.acciones.entraste_a', '¡Entraste a «{1}»!', [
          r!['nombre'],
        ]),
      );
    }
  }

  Future<void> _invitar() async {
    final app = AppScope.of(context);
    List<Map<String, dynamic>> amigos;
    // Los ya invitados (sin responder) no se pueden invitar otra vez: se
    // puede cancelar la invitación. Los que la rechazaron, esperan.
    Set<String> invitados;
    Map<String, DateTime> esperas;
    try {
      final rows = await app.client.rpc<List<dynamic>>('list_players');
      amigos = [
        for (final r in rows)
          if ((r as Map)['friend'] == 'friends') Map<String, dynamic>.from(r),
      ];
      final ya = await app.client.rpc<List<dynamic>>('rebano_invitados');
      invitados = {for (final x in ya) '$x'};
      final envios = await app.client.rpc<dynamic>('mis_envios');
      esperas = {
        for (final r
            in ((envios is Map ? envios['rechazos'] : null) as List? ??
                const []))
          if (r is Map && r['tipo'] == 'rebano')
            '${r['pid']}': ?DateTime.tryParse('${r['hasta']}')?.toLocal(),
      };
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'rebano_screen.invitar');
      if (mounted) await mostrarAvisoConexion(context);
      return;
    }
    if (!mounted) return;
    final pid = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            children: [
              Text(
                Interfaz.t(
                  'rebano.acciones.invitar_a_un_amigo',
                  'Invitar a un amigo',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                Interfaz.t(
                  'rebano.acciones.a_los_demas_jugadores_les_pu',
                  'A los demás jugadores les puedes pasar el código del rebaño.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              if (amigos.isEmpty)
                Text(
                  Interfaz.t(
                    'rebano.acciones.todavia_no_tienes_amigos_par',
                    'Todavía no tienes amigos para invitar.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              for (final a in amigos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      PlayerAvatar(
                        characterId:
                            (a['character_id'] as String?) ?? 'ovejita',
                        colorId: a['avatar_color'] as String?,
                        size: 40,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (a['name'] as String?) ??
                                  Interfaz.t(
                                    'rebano.acciones.jugador',
                                    'Jugador',
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (invitados.contains(a['pid']))
                              Text(
                                Interfaz.t(
                                  'rebano.acciones.invitacion_pendiente',
                                  'Invitación pendiente',
                                ),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 120,
                        child: _botonInvitar(
                          context,
                          '${a['pid']}',
                          invitado: invitados.contains(a['pid']),
                          espera: esperas['${a['pid']}'],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (pid == null || !mounted) return;
    if (pid.startsWith('cancelar:')) {
      final c = await _llamar('rebano_cancelar_invitacion', {
        'p_user': pid.substring(9),
      });
      if (c?['ok'] == true && mounted) {
        showGameToast(
          context,
          Interfaz.t(
            'rebano.acciones.invitacion_cancelada',
            'Invitación cancelada.',
          ),
        );
      }
      return;
    }
    final r = await _llamar('rebano_invitar', {'p_user': pid});
    if (r?['ok'] == true && mounted) {
      unawaited(PushService.notify('rebano', {'to': pid}));
      showGameToast(
        context,
        Interfaz.t('rebano.acciones.invitacion_enviada', 'Invitación enviada.'),
      );
    }
  }

  /// Invitar, «Invitación pendiente» (se puede cancelar) o la espera tras
  /// un rechazo.
  Widget _botonInvitar(
    BuildContext context,
    String pid, {
    required bool invitado,
    DateTime? espera,
  }) {
    if (invitado) {
      return AppButton(
        id: 'rebano.acciones.cancelar',
        label: Interfaz.t('rebano.acciones.cancelar_2', 'Cancelar'),
        color: Colors.white,
        compact: true,
        onPressed: () => Navigator.pop(context, 'cancelar:$pid'),
      );
    }
    if (espera != null && espera.isAfter(DateTime.now())) {
      final m = espera.difference(DateTime.now()).inMinutes;
      return AppButton(
        id: 'rebano.acciones.boton',
        label: m < 60
            ? Interfaz.f('rebano.acciones.en_min', 'En {1} min', [
                m.clamp(1, 59),
              ])
            : Interfaz.f('rebano.acciones.en_h', 'En {1} h', [(m / 60).ceil()]),
        color: PlayfulColors.blue,
        compact: true,
        onPressed: null,
      );
    }
    return AppButton(
      id: 'rebano.acciones.invitar',
      label: Interfaz.t('rebano.acciones.invitar_2', 'Invitar'),
      color: PlayfulColors.blue,
      compact: true,
      onPressed: () => Navigator.pop(context, pid),
    );
  }

  Future<void> _copiarCodigo(Rebano r) async {
    await Clipboard.setData(ClipboardData(text: '#${r.codigo}'));
    if (mounted) {
      showGameToast(
        context,
        Interfaz.f('rebano.acciones.codigo_copiado', 'Código copiado: #{1}', [
          r.codigo,
        ]),
      );
    }
  }

  /// El engranaje del rebaño: lo poco que se usa (copiar el código y salir)
  /// queda guardado aquí para que no esté a la vista todo el tiempo.
  /// El historial del rebaño (récords y lo más alto que alcanzó).
  Future<void> _verHistorial(Rebano r, RangosRebano rangos) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
          child: SafeArea(
            child: HistorialRebano(rebanoId: r.id, rangos: rangos),
          ),
        ),
      );

  Future<void> _ajustes(Rebano r, RangosRebano rangos) async {
    final elegido = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextoUnaLinea(
                r.nombre,
                estilo: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              // Lo del rebaño vive aquí: su historial, el código, salir…
              AppButton(
                id: 'rebano.acciones.historial',
                label: Interfaz.t(
                  'rebano.acciones.historial_texto',
                  'Historial del rebaño',
                ),
                color: PlayfulColors.purple,
                compact: true,
                icon: const IconoJuego(IconoJuego.copa, size: 24),
                onPressed: () => Navigator.pop(context, 'historial'),
              ),
              const SizedBox(height: 12),
              AppButton(
                id: 'rebano.acciones.copiar_codigo',
                label: Interfaz.f(
                  'rebano.acciones.copiar_el_codigo',
                  'Copiar el código #{1}',
                  [r.codigo],
                ),
                color: PlayfulColors.blue,
                compact: true,
                icon: const Icon(Icons.copy_rounded),
                onPressed: () => Navigator.pop(context, 'copiar'),
              ),
              const SizedBox(height: 18),
              // Solo, el pastor elimina el rebaño; si hay más, se sale.
              if (r.soyDueno && r.miembros.length <= 1)
                BotonServidor(
                  id: 'rebano.acciones.eliminar_el_rebano',
                  child: TextButton.icon(
                    onPressed: () => Navigator.pop(context, 'eliminar'),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: Text(
                      Interfaz.t(
                        'rebano.acciones.eliminar_el_rebano_2',
                        'Eliminar el rebaño',
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                    ),
                  ),
                )
              else
                BotonServidor(
                  id: 'rebano.acciones.salir_del_rebano',
                  child: TextButton.icon(
                    onPressed: () => Navigator.pop(context, 'salir'),
                    icon: const Icon(Icons.logout_rounded),
                    label: Text(
                      Interfaz.t(
                        'rebano.acciones.salir_del_rebano_2',
                        'Salir del rebaño',
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (elegido) {
      case 'historial':
        await _verHistorial(r, rangos);
      case 'copiar':
        await _copiarCodigo(r);
      case 'salir':
        await _salir(r);
      case 'eliminar':
        await _eliminar(r);
    }
  }

  Future<void> _eliminar(Rebano r) async {
    final si = await showGameDialog(
      context,
      title: Interfaz.f('rebano.acciones.eliminar_2', '¿Eliminar «{1}»?', [
        r.nombre,
      ]),
      message: Interfaz.t(
        'rebano.acciones.el_rebano_su_nombre_y_sus_se',
        'El rebaño, su nombre y sus semillas se borran para siempre. Tus perlas te las quedás.',
      ),
      confirmLabel: Interfaz.t('rebano.acciones.eliminar', 'Eliminar'),
      cancelLabel: Interfaz.t('rebano.acciones.volver', 'Volver'),
      confirmColor: PlayfulColors.red,
    );
    if (si && mounted) await _llamar('rebano_eliminar');
  }

  Future<void> _salir(Rebano r) async {
    final ultimo = r.miembros.length <= 1;
    final si = await showGameDialog(
      context,
      title: Interfaz.f('rebano.acciones.salir_de', '¿Salir de «{1}»?', [
        r.nombre,
      ]),
      message: ultimo
          ? Interfaz.t(
              'rebano.acciones.eres_el_ultimo_del_rebano_si',
              'Eres el último del rebaño: si sales, el rebaño se borra.',
            )
          : Interfaz.f(
              'rebano.acciones.las_semillas_que_sembraste_se_quedan',
              'Las semillas que sembraste se quedan en el rebaño: fueron tu aporte y ya no son tuyas. Tus perlas sí te las llevás, y se le descuentan al rebaño.{1}',
              [
                r.soyDueno
                    ? Interfaz.t(
                        'rebano.acciones.el_mando_pasa_al_miembro_mas',
                        ' El mando pasa al miembro más antiguo.',
                      )
                    : '',
              ],
            ),
      confirmLabel: Interfaz.t('rebano.acciones.salir', 'Salir'),
      cancelLabel: Interfaz.t('rebano.acciones.quedarme', 'Quedarme'),
      confirmColor: PlayfulColors.red,
    );
    if (si && mounted) await _llamar('rebano_salir');
  }

  Future<void> _opciones(MiembroRebano m) async {
    final elegido = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                m.nombre,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              AppButton(
                id: 'rebano.acciones.pasarle_el_mando',
                label: Interfaz.t(
                  'rebano.acciones.pasarle_el_mando_2',
                  'Pasarle el mando',
                ),
                color: PlayfulColors.blue,
                onPressed: () => Navigator.pop(context, 'mando'),
              ),
              const SizedBox(height: 10),
              AppButton(
                id: 'rebano.acciones.sacar_del_rebano',
                label: Interfaz.t(
                  'rebano.acciones.sacar_del_rebano_2',
                  'Sacar del rebaño',
                ),
                color: PlayfulColors.red,
                onPressed: () => Navigator.pop(context, 'sacar'),
              ),
            ],
          ),
        ),
      ),
    );
    if (elegido == null || !mounted) return;
    final si = await showGameDialog(
      context,
      title: elegido == 'mando'
          ? Interfaz.f(
              'rebano.acciones.sera_el_pastor',
              '¿{1} será el pastor?',
              [m.nombre],
            )
          : Interfaz.f('rebano.acciones.sacar_a', '¿Sacar a {1}?', [m.nombre]),
      message: elegido == 'mando'
          ? Interfaz.t(
              'rebano.acciones.va_a_poder_sacar_miembros_y',
              'Va a poder sacar miembros y pasar el mando. Tú sigues en el rebaño.',
            )
          : Interfaz.t(
              'rebano.acciones.sus_perlas_dejan_de_sumar_para',
              'Sus perlas dejan de sumar para el rebaño.',
            ),
      confirmLabel: elegido == 'mando'
          ? Interfaz.t('rebano.acciones.pasar_el_mando', 'Pasar el mando')
          : Interfaz.t('rebano.acciones.sacar', 'Sacar'),
      cancelLabel: Interfaz.t('rebano.acciones.volver_2', 'Volver'),
      confirmColor: elegido == 'mando' ? PlayfulColors.blue : PlayfulColors.red,
    );
    if (!si || !mounted) return;
    await _llamar(elegido == 'mando' ? 'rebano_pasar_mando' : 'rebano_sacar', {
      'p_user': m.pid,
    });
  }

  void _perfil(Rebano r, MiembroRebano m) {
    final ids = [for (final x in r.miembros) x.pid];
    unawaited(
      Navigator.of(context).push(
        RutaServidor<void>(
          builder: (_) =>
              PerfilJugadorScreen(jugadores: ids, inicial: ids.indexOf(m.pid)),
        ),
      ),
    );
  }
}
