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
          subtitle: 'El mapa de la Biblia',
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
          subtitle: 'Gira y encuentra',
          icon: Icons.casino_rounded,
          color: PlayfulColors.red,
          onTap: () => _open(const RouletteScreen(), conexion: true),
        ),
      if (trivia != null) ...[
        _ModeTile(
          compacto: true,
          clave: 'girar',
          title: Interfaz.t('home.secciones.a_girar_2', '¡A girar!'),
          subtitle: 'Gira y gana las 5',
          icon: Icons.casino_rounded,
          color: PlayfulColors.red,
          onTap: () => _open(const RouletteScreen(), conexion: true),
        ),
        _ModeTile(
          compacto: true,
          clave: 'trivia',
          title: trivia.displayName,
          subtitle: 'Rondas de preguntas',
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
            _Counter(
              icon: const EspigaIcon(size: 24),
              value: state.espigas,
              label: names.food,
            ),
            const SizedBox(width: 8),
          ],
          if (!oculto.contains('talentos'))
            _Counter(
              icon: const TalentoIcon(size: 24),
              value: state.talentos,
              label: names.coins,
            ),
          const Spacer(),
          if (!oculto.contains('lamparas')) _LampCounter(state: state),
        ],
      ),
      const SizedBox(height: 8),
      // Los chiquitos de arriba (ayuda, avisos, ajustes...), a la derecha,
      // en el cielo libre. Cuáles y en qué orden: diseno.json → inicio.arriba.
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          for (final (i, b) in _arriba(state).indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            _Chico(child: b),
          ],
        ],
      ),
    ];
  }

  /// Los botones chiquitos de arriba según el diseño del servidor.
  List<Widget> _arriba(AppState state) {
    final diseno = DisenoDatos.instancia.value;
    return [
      for (final id in diseno.arriba)
        if (diseno.botones[id]?.oculto != true)
          if (diseno.botones[id]?.accion == null || id == 'ayuda')
            ?switch (id) {
              'ayuda' => const BotonAyuda(clave: 'inicio'),
              'avisos' => CampanaBoton(
                cuenta: _avisos,
                onTap: () => _open(const AvisosScreen(), recursos: false),
              ),
              'ajustes' => _RoundButton(
                icon: Icons.settings_outlined,
                tooltip: Interfaz.t('home.secciones.ajustes', 'Ajustes'),
                onTap: () =>
                    _open(SettingsScreen(state: state), recursos: false),
              ),
              _ => _chicoDe(id),
            }
          else
            _chicoDe(id),
    ].nonNulls.toList();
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
    final ancho = box.maxWidth - 2 * 76;
    final tamano = math.max(60.0, math.min(ancho * 0.95, box.maxHeight - 40));
    // Alto justo para la ovejita o los botones (lo que sea más alto): así no
    // quedan huecos y la panza sube; lo que sobra se reparte arriba y abajo.
    final botones = math.max(
      _destinos(diseno.izquierda).length,
      _destinos(diseno.derecha).length,
    );
    final alto = math.min(
      box.maxHeight,
      math.max(tamano * 1220 / 900 + 48, botones * 92.0),
    );
    Widget columna(List<String> ids) => SizedBox(
      height: alto,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, (_, d)) in _destinos(ids).indexed) ...[
              if (i > 0) const SizedBox(height: 14),
              _SideButton(
                icon: d.icono,
                imagen: d.imagen,
                label: d.titulo,
                color: d.color,
                globo: d.globo,
                onTap: d.accion,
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
                  OvejitaEscena(
                    characterId: mascot.characterId,
                    mood: _mood ?? _restingMood(mascot),
                    accessories: mascot.equippedAccessories,
                    size: tamano,
                    editable: true,
                    onTapOvejita: () => _dormida
                        ? _despertar()
                        : _setMoodFor(
                            MascotMood.happy,
                            const Duration(seconds: 2),
                          ),
                  ),
                  _NameTag(name: mascot.name, playful: playful),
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
        playful ? 'MODOS DE JUEGO' : 'Modos de juego',
        fontSize: playful ? 28 : 18,
        letterSpacing: playful ? 1.5 : 0.3,
        textAlign: playful ? TextAlign.center : TextAlign.start,
      ),
      const SizedBox(height: 12),
      // La liga, bien grande: todos los niños y mayores compiten
      // (de 3 a 6 años, solo con minijuegos).
      _LigaBanner(
        grupo: GrupoLiga.de(state.ageGroup),
        // La liga tiene su propio lugar: mi rango, la escalera y el ranking.
        onTap: () => _open(const LigaScreen(), recursos: false),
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
                      child: modo,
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
          apagado:
              _etiquetaApagado(config.games[game.id]) ??
              (JuegosDesbloqueo.instancia.abierto(game.id)
                  ? null
                  : '🔒 ${JuegosDesbloqueo.instancia.precio}'),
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
    if (r.proximamente) return 'Próximamente';
    return r.aviso ?? 'No disponible';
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
      title: r.proximamente ? '¡Muy pronto!' : 'No disponible',
      message:
          r.aviso ??
          MensajesServidor.de(
            r.proximamente ? 'juego_proximamente' : 'juego_no_disponible',
            r.proximamente
                ? 'Este juego llega pronto. ¡Atento a las novedades!'
                : 'Este juego no está disponible por ahora. ¡Vuelve pronto!',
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
        title: '$nombre tiene candado',
        message:
            'Juega ${d.partidasMin - d.partidas} partidas más y después lo '
            'desbloqueas con ${d.precio} $talentos.',
      );
      return;
    }
    final si = await showGameDialog(
      context,
      title: '¿Desbloquear $nombre?',
      message: 'Cuesta ${d.precio} $talentos. Una vez desbloqueado, es tuyo.',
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
      showGameToast(context, '¡$nombre desbloqueado!');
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
            ? 'Te faltan $talentos. Gánalos en paradas, misiones y minijuegos.'
            : 'Intenta de nuevo en un rato.',
      ),
    );
  }
}
