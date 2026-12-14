// Inicio: las secciones de la pantalla (cabecera, ovejita con sus botones,
// modos de juego y tarjetas de minijuegos). Cada una se arma por separado.
part of '../home_screen.dart';

extension _HomeSecciones on _HomeScreenState {
  /// Aventura, ¡A girar! y Trivia (según la edad).
  List<Widget> _modos(AppState state, GameModule? trivia) {
    final config = state.config;
    return <Widget>[
      // Con una misión secreta activa, un «!» en la esquina.
      ListenableBuilder(
        listenable: EventosServidor.instancia,
        builder: (context, child) => Stack(
          clipBehavior: Clip.none,
          children: [
            child!,
            if (EventosServidor.instancia.misiones.isNotEmpty)
              const Positioned(
                top: -6,
                right: -4,
                child: IgnorePointer(child: GloboAviso(GloboAviso.alerta)),
              ),
          ],
        ),
        child: _ModeTile(
          compacto: true,
          clave: 'aventura',
          title: Interfaz.t('home.secciones.aventura', 'Aventura'),
          subtitle: Interfaz.t(
            'home.secciones.el_mapa_de_la_biblia',
            'El mapa de la Biblia',
          ),
          icon: Icons.map_rounded,
          color: PlayfulColors.orange,
          onTap: () => _open(const WorldMapScreen()),
        ),
      ),
      if (trivia == null && state.ageGroup == AgeGroup.kids3to6)
        _ModeTile(
          compacto: true,
          clave: 'girar',
          fraseClave: 'frase_chicos',
          title: Interfaz.t('home.secciones.a_girar', '¡A girar!'),
          subtitle: Interfaz.t(
            'home.secciones.gira_y_encuentra',
            'Gira y encuentra',
          ),
          icon: Icons.casino_rounded,
          color: PlayfulColors.red,
          onTap: () => _open(const RouletteScreen(), conexion: true),
        ),
      if (trivia != null) ...[
        _ModeTile(
          compacto: true,
          clave: 'girar',
          title: Interfaz.t('home.secciones.a_girar_2', '¡A girar!'),
          subtitle: Interfaz.t(
            'home.secciones.gira_y_gana_las_5',
            'Gira y gana las 5',
          ),
          icon: Icons.casino_rounded,
          color: PlayfulColors.red,
          onTap: () => _open(const RouletteScreen(), conexion: true),
        ),
        _ModeTile(
          compacto: true,
          clave: 'trivia',
          title: trivia.displayName,
          subtitle: Interfaz.t(
            'home.secciones.rondas_de_preguntas',
            'Rondas de preguntas',
          ),
          icon: Icons.quiz_rounded,
          color: PlayfulColors.blue,
          onTap: () => _abrirJuego(
            config.games[trivia.id],
            () => _open(
              Builder(
                builder: (context) => trivia.buildScreen(
                  context,
                  config: config.games[trivia.id]?.config ?? const {},
                ),
              ),
              conexion: true,
            ),
          ),
        ),
      ],
    ];
  }

  /// Perfil, nivel, avisos, ajustes y los contadores.
  List<Widget> _cabecera(AppState state, Mascot mascot) {
    final names = state.config.economy;
    final oculto = DisenoDatos.instancia.value.ocultar;
    return [
      Row(
        children: [
          Semantics(
            label: Interfaz.t('home.secciones.mi_perfil', 'Mi perfil'),
            button: true,
            child: BotonServidor(
              id: 'home.secciones.toque_toque',
              child: GestureDetector(
                onTap: () =>
                    _open(ProfileScreen(state: state), recursos: false),
                child: PlayerAvatar(
                  characterId: mascot.characterId,
                  colorId: state.profile?.avatarColor,
                  size: 54,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // El nivel ocupa todo el ancho: se lee entero y al tocarlo se ve
          // el detalle.
          Expanded(
            child: BotonServidor(
              id: 'home.secciones.toque_toque_2',
              child: GestureDetector(
                onTap: () => unawaited(mostrarMiNivel(context)),
                child: _LevelPill(
                  level: state.level,
                  name: state.levelName,
                  stepsName: names.steps,
                ),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          if (!oculto.contains('espigas')) ...[
            Pieza(
              id: 'inicio.espigas',
              child: _Counter(
                icon: const EspigaIcon(size: 24),
                value: state.espigas,
                label: names.food,
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (!oculto.contains('talentos'))
            Pieza(
              id: 'inicio.talentos',
              child: _Counter(
                icon: const TalentoIcon(size: 24),
                value: state.talentos,
                label: names.coins,
              ),
            ),
          const Spacer(),
          if (!oculto.contains('lamparas'))
            Pieza(
              id: 'inicio.lamparas',
              child: _LampCounter(state: state),
            ),
        ],
      ),
      const SizedBox(height: 8),
      // Los chiquitos de arriba (ayuda, avisos, ajustes...), a la derecha,
      // en el cielo libre. Cuáles y en qué orden: diseno.json → inicio.arriba.
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          for (final (i, (id, b)) in _arriba(state).indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Pieza(
              id: 'inicio.arriba.$id',
              child: _Chico(child: b),
            ),
          ],
        ],
      ),
    ];
  }

  /// Los botones chiquitos de arriba según el diseño del servidor.
  List<(String, Widget)> _arriba(AppState state) {
    final diseno = DisenoDatos.instancia.value;
    Widget? uno(String id) {
      if (diseno.botones[id]?.oculto == true) return null;
      if (diseno.botones[id]?.accion != null && id != 'ayuda') {
        return _chicoDe(id);
      }
      return switch (id) {
        'ayuda' => const BotonAyuda(clave: 'inicio'),
        'avisos' => CampanaBoton(
          cuenta: _avisos,
          onTap: () => _open(const AvisosScreen(), recursos: false),
        ),
        'ajustes' => _RoundButton(
          icon: Icons.settings_outlined,
          tooltip: Interfaz.t('home.secciones.ajustes', 'Ajustes'),
          onTap: () => _open(SettingsScreen(state: state), recursos: false),
        ),
        _ => _chicoDe(id),
      };
    }

    return [
      for (final id in diseno.arriba)
        if (uno(id) case final w?) (id, w),
    ];
  }

  /// Un destino cualquiera como botón redondo chiquito.
  Widget? _chicoDe(String id) {
    final d = _destino(id);
    if (d == null) return null;
    return Semantics(
      button: true,
      label: d.titulo,
      child: BotonServidor(
        id: 'home.secciones.toque_toque_3',
        child: GestureDetector(
          onTap: d.accion,
          child: Container(
            width: 52,
            height: 52,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: d.color,
              shape: BoxShape.circle,
              border: Border.all(color: PlayfulColors.outline, width: 3),
            ),
            child: _dibujo(d, tamano: 28, color: Colors.white),
          ),
        ),
      ),
    );
  }

  /// La ovejita en el medio con los botones a los costados. Ocupa todo el
  /// alto que le da [box]: la ovejita crece o se achica para llenarlo, y
  /// los botones se achican si no entran. Qué botones van y en qué orden
  /// lo decide el servidor (assets/diseno/diseno.json).
  Widget _ovejaYBotones(Mascot mascot, BoxConstraints box, bool playful) {
    final diseno = DisenoDatos.instancia.value;
    // La ovejita llena el ancho que queda entre los botones (sin pasarse
    // del alto, dejando lugar para su nombre).
    final estilo = diseno.inicioEstilo;
    final medallon = estilo.conMedallones ? estilo.tamano : 0.0;
    final ancho = box.maxWidth - 2 * (medallon > 0 ? medallon + 6 : 76);
    final tamano = math.max(60.0, math.min(ancho * 0.95, box.maxHeight - 40));
    // Alto justo para la ovejita o los botones (lo que sea más alto): así no
    // quedan huecos y la panza sube; lo que sobra se reparte arriba y abajo.
    final botones = math.max(
      _destinos(diseno.izquierda).length,
      _destinos(diseno.derecha).length,
    );
    final alto = math.min(
      box.maxHeight,
      math.max(
        tamano * 1220 / 900 + 48,
        botones * (medallon > 0 ? medallon + 10 : 92.0),
      ),
    );
    Widget columna(List<String> ids) => SizedBox(
      height: alto,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, (id, d)) in _destinos(ids).indexed) ...[
              if (i > 0) SizedBox(height: medallon > 0 ? 10 : 14),
              Pieza(
                id: 'inicio.boton.$id',
                child: Apagado(
                  apagado: d.apagado,
                  child: _SideButton(
                    icon: d.icono,
                    imagen: estilo.imagenes[id] ?? d.imagen,
                    medallon: estilo.imagenes[id] == null ? 0 : medallon,
                    label: d.titulo,
                    color: d.color,
                    globo: d.globo,
                    onTap: d.accion,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    return SizedBox(
      height: alto,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          columna(diseno.izquierda),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Con su estante de fondo y lo que tenga al lado. Dormida:
                  // se despierta sorprendida; despierta: se pone contenta.
                  Pieza(
                    id: 'inicio.ovejita',
                    child: OvejitaEscena(
                      characterId: mascot.characterId,
                      mood: _mood ?? _restingMood(mascot),
                      accessories: mascot.equippedAccessories,
                      size: tamano,
                      editable: true,
                      conMedallas: false,
                      onTapOvejita: () => _dormida
                          ? _despertar()
                          : _setMoodFor(
                              MascotMood.happy,
                              const Duration(seconds: 2),
                            ),
                    ),
                  ),
                  Pieza(
                    id: 'inicio.nombre',
                    child: _NameTag(name: mascot.name, playful: playful),
                  ),
                ],
              ),
            ),
          ),
          columna(diseno.derecha),
        ],
      ),
    );
  }

  /// Título, la liga y los modos de juego uno al lado del otro.
  List<Widget> _modosDeJuego(AppState state, List<Widget> modos, bool playful) {
    return [
      SceneText(
        playful
            ? Interfaz.t('home.secciones.modos_de_juego', 'MODOS DE JUEGO')
            : Interfaz.t('home.secciones.modos_de_juego_2', 'Modos de juego'),
        fontSize: playful ? 28 : 18,
        letterSpacing: playful ? 1.5 : 0.3,
        textAlign: playful ? TextAlign.center : TextAlign.start,
      ),
      const SizedBox(height: 12),
      // La liga, bien grande: todos los niños y mayores compiten
      // (de 3 a 6 años, solo con minijuegos).
      Pieza(
        id: 'inicio.liga',
        // Sin buena conexión la liga se ve apagada y solo avisa.
        child: Apagado(
          apagado: state.offline,
          child: _LigaBanner(
            grupo: GrupoLiga.de(state.ageGroup),
            // La liga tiene su propio lugar: mi rango, la escalera y el
            // ranking.
            onTap: state.offline
                ? () => unawaited(
                    _probarYAbrir(
                      () => _open(const LigaScreen(), recursos: false),
                    ),
                  )
                : () => _open(const LigaScreen(), recursos: false),
          ),
        ),
      ),
      const SizedBox(height: 12),
      // Aventura, ¡A girar! y Trivia, uno al lado del otro; las frases de
      // abajo, todas del mismo tamaño (el que le sirve a la más larga).
      LayoutBuilder(
        builder: (context, box) {
          const separacion = 10.0;
          const margenFrase = 12.0;
          final ancho =
              (box.maxWidth - separacion * (modos.length - 1)) / modos.length -
              margenFrase;
          return TamanoComun(
            tamano: Diseno.tamanoParaTodos(
              textos: [
                for (final m in modos.whereType<_ModeTile>()) ?m.fraseEscudo,
              ],
              estilo: _ModeTile.estiloFrase(playful),
              ancho: ancho,
              escala: MediaQuery.textScalerOf(context),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, modo) in modos.indexed) ...[
                  if (i > 0) const SizedBox(width: separacion),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: modos.length >= 3 ? 0.92 : 1.3,
                      child: Pieza(
                        id: 'inicio.modo.${modo is _ModeTile ? modo.clave : i}',
                        child: modo,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    ];
  }

  /// Las tarjetas de los minijuegos (y los que vienen, apagados).
  List<Widget> _tarjetasMinijuegos(
    AppState state,
    Mascot mascot,
    List<GameModule> games,
  ) {
    final config = state.config;
    return [
      for (final (i, game) in games.indexed)
        _MiniGameTile(
          juego: game.id,
          title: game.displayName,
          color: PlayfulColors.cycle[i % PlayfulColors.cycle.length],
          cover: game is LevelGameModule ? game.cover : null,
          level: game is LevelGameModule ? state.minigameLevel(game.id) : null,
          nuevo: config.games[game.id]?.nuevo ?? false,
          apagado:
              _etiquetaApagado(config.games[game.id]) ??
              (JuegosDesbloqueo.instancia.abierto(game.id)
                  ? null
                  : '${JuegosDesbloqueo.instancia.precio}'),
          conCandado:
              _etiquetaApagado(config.games[game.id]) == null &&
              !JuegosDesbloqueo.instancia.abierto(game.id),
          picture: MascotAvatar(
            characterId: mascot.characterId,
            mood: game.cardMood,
            size: 70,
          ),
          onTap: () => _abrirJuego(
            config.games[game.id],
            juego: game.id,
            nombre: game.displayName,
            () => _open(
              Builder(
                builder: (context) => game.buildScreen(
                  context,
                  config: config.games[game.id]?.config ?? const {},
                ),
              ),
            ),
          ),
        ),
      // Juegos que vienen: el servidor los anuncia, apagados.
      for (final (i, r) in GameRegistry.proximos(
        config: config,
        ageGroup: state.ageGroup,
      ).indexed)
        _MiniGameTile(
          juego: r.id,
          title: r.nombre ?? r.id,
          color: PlayfulColors
              .cycle[(games.length + i) % PlayfulColors.cycle.length],
          cover: r.portada,
          apagado: _etiquetaApagado(r),
          picture: MascotAvatar(
            characterId: mascot.characterId,
            mood: MascotMood.happy,
            size: 70,
          ),
          onTap: () => _abrirJuego(r, () async {}),
        ),
    ];
  }

  /// Cartel de un juego apagado desde el servidor (null si se juega).
  String? _etiquetaApagado(RemoteGameEntry? r) {
    if (r == null || r.disponible) return null;
    if (r.proximamente) {
      return Interfaz.t('home.secciones.proximamente', 'Próximamente');
    }
    return r.aviso ??
        Interfaz.t('home.secciones.no_disponible', 'No disponible');
  }

  /// Abre el juego, o explica por qué no se puede (texto del servidor). Si
  /// tiene candado, ofrece desbloquearlo con talentos.
  Future<void> _abrirJuego(
    RemoteGameEntry? r,
    Future<void> Function() abrir, {
    String? juego,
    String? nombre,
  }) async {
    if ((r == null || r.disponible) &&
        juego != null &&
        !JuegosDesbloqueo.instancia.abierto(juego)) {
      return _desbloquear(juego, nombre ?? juego);
    }
    if (r == null || r.disponible) return abrir();
    await showGameDialog(
      context,
      title: r.proximamente
          ? Interfaz.t('home.secciones.muy_pronto', '¡Muy pronto!')
          : Interfaz.t('home.secciones.no_disponible_2', 'No disponible'),
      message:
          r.aviso ??
          MensajesServidor.de(
            r.proximamente ? 'juego_proximamente' : 'juego_no_disponible',
            r.proximamente
                ? Interfaz.t(
                    'home.secciones.este_juego_llega_pronto_atento_a',
                    'Este juego llega pronto. ¡Atento a las novedades!',
                  )
                : Interfaz.t(
                    'home.secciones.este_juego_no_esta_disponible_por',
                    'Este juego no está disponible por ahora. ¡Vuelve pronto!',
                  ),
          ),
    );
  }

  /// Desbloquear un juego con talentos (el servidor decide y cobra).
  Future<void> _desbloquear(String juego, String nombre) async {
    final d = JuegosDesbloqueo.instancia;
    final talentos = widget.state.config.economy.coins;
    if (d.partidas < d.partidasMin) {
      await showGameDialog(
        context,
        title: Interfaz.f('home.secciones.tiene_candado', '{1} tiene candado', [
          nombre,
        ]),
        message: Interfaz.f(
          'home.secciones.juega_partidas_mas_y_despues_lo',
          'Juega {1} partidas más y después lo desbloqueas con {2} {3}.',
          [d.partidasMin - d.partidas, d.precio, talentos],
        ),
      );
      return;
    }
    final si = await showGameDialog(
      context,
      title: Interfaz.f('home.secciones.desbloquear_2', '¿Desbloquear {1}?', [
        nombre,
      ]),
      message: Interfaz.f(
        'home.secciones.cuesta_una_vez_desbloqueado_es_tuyo',
        'Cuesta {1} {2}. Una vez desbloqueado, es tuyo.',
        [d.precio, talentos],
      ),
      confirmLabel: Interfaz.t('home.secciones.desbloquear', 'Desbloquear'),
      cancelLabel: Interfaz.t('home.secciones.ahora_no', 'Ahora no'),
    );
    if (!si || !mounted) return;
    Map<String, dynamic> r;
    try {
      r = await d.desbloquear(widget.state.client, juego);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'inicio.desbloquear');
      if (mounted) await mostrarAvisoConexion(context);
      return;
    }
    if (!mounted) return;
    if (r['ok'] == true) {
      widget.state.applyTotals(r);
      _redibujar(() {});
      showGameToast(
        context,
        Interfaz.f('home.secciones.desbloqueado', '¡{1} desbloqueado!', [
          nombre,
        ]),
      );
      return;
    }
    await showGameDialog(
      context,
      title: Interfaz.t(
        'home.secciones.no_se_pudo_desbloquear',
        'No se pudo desbloquear',
      ),
      message: MensajesServidor.de(
        r['reason'] as String?,
        r['reason'] == 'no_talentos'
            ? Interfaz.f(
                'home.secciones.te_faltan_ganalos_en_paradas_misiones',
                'Te faltan {1}. Gánalos en paradas, misiones y minijuegos.',
                [talentos],
              )
            : Interfaz.t(
                'home.secciones.intenta_de_nuevo_en_un_rato',
                'Intenta de nuevo en un rato.',
              ),
      ),
    );
  }
}
