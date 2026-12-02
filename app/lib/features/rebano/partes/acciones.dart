// Rebaño: cargar, crear, unirse, invitar, salir y opciones.
part of '../rebano_screen.dart';

extension _RebanoAcciones on _RebanoScreenState {
  Future<void> _mensajes() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const MensajesScreen(rebano: true),
      ),
    );
    if (mounted) await _contarMensajes();
  }

  Future<void> _responderPedido(Solicitud s, bool aceptar) async {
    final r = await _llamar('rebano_solicitud_responder', {
      'p_user': s.pid,
      'p_aceptar': aceptar,
    });
    if (r?['ok'] == true && aceptar && mounted) {
      showGameToast(context, '¡${s.nombre} ya es parte del rebaño!');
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
      } catch (_) {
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
    } catch (_) {
      if (mounted) await mostrarAvisoConexion(context);
    }
    if (mounted) _redibujar(() => _ocupado = false);
    if (r != null && r['ok'] != true && mounted) {
      showGameToast(context, _RebanoScreenState._motivo('${r['reason']}'));
    }
    if (r != null && r['ok'] == true && mounted) await _recargar();
    return r;
  }

  static String _RebanoScreenState._motivo(String m) => switch (m) {
    'nombre_corto' => 'El nombre tiene que tener al menos 3 letras.',
    'nombre_usado' => 'Ya hay un rebaño con ese nombre. Prueba con otro.',
    'ya_tienes' => 'Ya estás en un rebaño.',
    'ya_tiene' => 'Ese jugador ya está en un rebaño.',
    'lleno' => 'Ese rebaño ya está completo.',
    'no_existe' => 'No hay ningún rebaño con ese código en tu grupo de edad.',
    'other_group' => 'Solo puedes invitar a jugadores de tu grupo de edad.',
    'ya_invitado' => 'Ya lo invitaste: falta que responda.',
    _ => 'No se pudo. Intenta de nuevo.',
  };

  Future<void> _crear() async {
    final nombre = await _pedirTexto(
      context,
      titulo: 'Nombre de tu rebaño',
      pista: 'Por ejemplo: Los del Jordán',
      boton: 'Crear rebaño',
      largo: 24,
    );
    if (nombre == null || !mounted) return;
    final r = await _llamar('rebano_crear', {'p_nombre': nombre});
    if (r?['ok'] == true && mounted) {
      showGameToast(context, '¡Tu rebaño «$nombre» ya está listo!');
    }
  }

  Future<void> _unirme() async {
    final codigo = await _pedirTexto(
      context,
      titulo: 'Código del rebaño',
      pista: '#REB-XXXX',
      boton: 'Entrar',
      largo: 12,
    );
    if (codigo == null || !mounted) return;
    final r = await _llamar('rebano_unirse', {'p_codigo': codigo});
    if (r?['ok'] == true && mounted) {
      showGameToast(context, '¡Entraste a «${r!['nombre']}»!');
    }
  }

  Future<void> _invitar() async {
    final app = AppScope.of(context);
    List<Map<String, dynamic>> amigos;
    // Los ya invitados (sin responder) no se pueden invitar otra vez.
    Set<String> invitados;
    try {
      final rows = await app.client.rpc<List<dynamic>>('list_players');
      amigos = [
        for (final r in rows)
          if ((r as Map)['friend'] == 'friends') Map<String, dynamic>.from(r),
      ];
      final ya = await app.client.rpc<List<dynamic>>('rebano_invitados');
      invitados = {for (final x in ya) '$x'};
    } catch (_) {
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
              const Text(
                'Invitar a un amigo',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'A los demás jugadores les puedes pasar el código del rebaño.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              if (amigos.isEmpty)
                const Text(
                  'Todavía no tienes amigos para invitar.',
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
                        child: Text(
                          (a['name'] as String?) ?? 'Jugador',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 110,
                        child: AppButton(
                          label: invitados.contains(a['pid'])
                              ? 'Invitado'
                              : 'Invitar',
                          color: PlayfulColors.blue,
                          compact: true,
                          onPressed: invitados.contains(a['pid'])
                              ? null
                              : () =>
                                    Navigator.pop(context, a['pid'] as String?),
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
    final r = await _llamar('rebano_invitar', {'p_user': pid});
    if (r?['ok'] == true && mounted) {
      unawaited(PushService.notify('rebano', {'to': pid}));
      showGameToast(context, 'Invitación enviada.');
    }
  }

  Future<void> _salir(Rebano r) async {
    final ultimo = r.miembros.length <= 1;
    final si = await showGameDialog(
      context,
      title: '¿Salir de «${r.nombre}»?',
      message: ultimo
          ? 'Eres el último del rebaño: si sales, el rebaño se borra.'
          : 'Tus perlas dejan de sumar para este rebaño.'
                '${r.soyDueno ? ' El mando pasa al miembro más antiguo.' : ''}',
      confirmLabel: 'Salir',
      cancelLabel: 'Quedarme',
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
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'Pasarle el mando',
                color: PlayfulColors.blue,
                onPressed: () => Navigator.pop(context, 'mando'),
              ),
              const SizedBox(height: 10),
              AppButton(
                label: 'Sacar del rebaño',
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
          ? '¿${m.nombre} será el pastor?'
          : '¿Sacar a ${m.nombre}?',
      message: elegido == 'mando'
          ? 'Va a poder sacar miembros y pasar el mando. Tú sigues en el '
                'rebaño.'
          : 'Sus perlas dejan de sumar para el rebaño.',
      confirmLabel: elegido == 'mando' ? 'Pasar el mando' : 'Sacar',
      cancelLabel: 'Volver',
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
        MaterialPageRoute<void>(
          builder: (_) =>
              PerfilJugadorScreen(jugadores: ids, inicial: ids.indexOf(m.pid)),
        ),
      ),
    );
  }
}
