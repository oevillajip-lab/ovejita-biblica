// Inicio: las secciones de la pantalla (cabecera, ovejita con sus botones,
// amigos, modos de juego y minijuegos). Cada una se arma por separado.
part of '../home_screen.dart';

extension _HomeSecciones on _HomeScreenState {
  /// Aventura, ¡A girar! y Trivia (según la edad).
  List<Widget> _modos(AppState state, GameModule? trivia) {
    final config = state.config;
    return <Widget>[
      _ModeTile(
        compacto: true,
        clave: 'aventura',
        title: 'Aventura',
        subtitle: 'El mapa de la Biblia',
        icon: Icons.map_rounded,
        color: PlayfulColors.orange,
        onTap: () => _open(const WorldMapScreen()),
      ),
      if (trivia == null && state.ageGroup == AgeGroup.kids3to6)
        _ModeTile(
          compacto: true,
          clave: 'girar',
          fraseClave: 'frase_chicos',
          title: '¡A girar!',
          subtitle: 'Gira y encuentra',
          icon: Icons.casino_rounded,
          color: PlayfulColors.red,
          onTap: () => _open(const RouletteScreen(), conexion: true),
        ),
      if (trivia != null) ...[
        _ModeTile(
          compacto: true,
          clave: 'girar',
          title: '¡A girar!',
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
    return [
      Row(
        children: [
          Semantics(
            label: 'Mi perfil',
            button: true,
            child: GestureDetector(
              onTap: () => _open(ProfileScreen(state: state), recursos: false),
              child: PlayerAvatar(
                characterId: mascot.characterId,
                colorId: state.profile?.avatarColor,
                size: 54,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _LevelPill(
              level: state.level,
              name: state.levelName,
              stepsName: names.steps,
            ),
          ),
          const SizedBox(width: 10),
          // La campanita: avisos del juego.
          CampanaBoton(
            cuenta: _avisos,
            onTap: () => _open(const AvisosScreen(), recursos: false),
          ),
          const SizedBox(width: 8),
          _RoundButton(
            icon: Icons.settings_outlined,
            tooltip: 'Ajustes',
            onTap: () => _open(SettingsScreen(state: state), recursos: false),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          _Counter(
            icon: const EspigaIcon(size: 24),
            value: state.espigas,
            label: names.food,
          ),
          const SizedBox(width: 8),
          _Counter(
            icon: const TalentoIcon(size: 24),
            value: state.talentos,
            label: names.coins,
          ),
          const Spacer(),
          _LampCounter(state: state),
        ],
      ),
    ];
  }

  /// La ovejita en el medio con los botones a los costados.
  Widget _ovejaYBotones(Mascot mascot, BoxConstraints box, bool playful) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Column(
          children: [
            _SideButton(
              icon: Icons.checkroom_rounded,
              label: 'Armario',
              color: PlayfulColors.purple,
              onTap: () => _open(const WardrobeScreen()),
            ),
            const SizedBox(height: 14),
            _SideButton(
              icon: Icons.mood_rounded,
              label: 'Gestos',
              color: PlayfulColors.orange,
              onTap: _showMoods,
            ),
            const SizedBox(height: 14),
            _SideButton(
              imagen: 'assets/rebanos/rango-1.png',
              globo: _sinLeer.rebano,
              label: 'Rebaño',
              color: PlayfulColors.green,
              onTap: () => _open(const RebanoScreen(), recursos: false),
            ),
          ],
        ),
        Expanded(
          child: Column(
            children: [
              GestureDetector(
                // Dormida: se despierta sorprendida. Despierta:
                // se pone contenta.
                onTap: () => _dormida
                    ? _despertar()
                    : _setMoodFor(MascotMood.happy, const Duration(seconds: 2)),
                child: MascotAvatar(
                  characterId: mascot.characterId,
                  mood: _mood ?? _restingMood(mascot),
                  accessories: mascot.equippedAccessories,
                  size: box.maxWidth * 0.48,
                ),
              ),
              _NameTag(name: mascot.name, playful: playful),
            ],
          ),
        ),
        Column(
          children: [
            _SideButton(
              icon: Icons.auto_stories_rounded,
              label: 'Álbum',
              color: PlayfulColors.blue,
              onTap: () => _open(const AlbumScreen()),
            ),
            const SizedBox(height: 14),
            _SideButton(
              icon: Icons.movie_filter_rounded,
              label: 'Historias',
              color: PlayfulColors.green,
              onTap: () => _open(const StoryPickerScreen()),
            ),
            const SizedBox(height: 14),
            _SideButton(
              icon: Icons.menu_book_rounded,
              label: 'Biblia',
              color: PlayfulColors.yellow,
              onTap: () => _open(const BibleScreen(), recursos: false),
            ),
          ],
        ),
      ],
    );
  }

  /// Amigos y desafíos, misiones y logros.
  List<Widget> _amigosMisionesLogros() {
    return [
      // Amigos bien a la vista: jugadores, solicitudes y desafíos.
      AppButton(
        label: 'Amigos y desafíos',
        color: PlayfulColors.blue,
        icon: const Icon(Icons.groups_rounded),
        onPressed: () => _open(const PlayersScreen(), recursos: false),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                AppButton(
                  label: 'Misiones',
                  color: PlayfulColors.orange,
                  compact: true,
                  icon: const Icon(Icons.flag_rounded),
                  onPressed: _abrirMisiones,
                ),
                if (_claimable > 0)
                  Positioned(
                    right: -4,
                    top: -8,
                    child: _Badge(count: _claimable),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AppButton(
              label: 'Logros',
              color: PlayfulColors.purple,
              compact: true,
              icon: const Icon(Icons.emoji_events_rounded),
              onPressed: () =>
                  _open(const AchievementsScreen(), recursos: false),
            ),
          ),
        ],
      ),
    ];
  }

  /// Título, la liga y los modos de juego uno al lado del otro.
  List<Widget> _modosDeJuego(AppState state, List<Widget> modos, bool playful) {
    return [
      const SizedBox(height: 22),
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
        onTap: () => _open(const DesafiosScreen(), recursos: false),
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

  /// Título y la grilla de minijuegos.
  List<Widget> _minijuegos(
    AppState state,
    Mascot mascot,
    List<GameModule> games,
    bool playful,
  ) {
    final config = state.config;
    return [
      const SizedBox(height: 22),
      if (games.isNotEmpty) ...[
        SceneText(
          key: _llaveMinijuegos,
          playful ? 'MINIJUEGOS' : 'Minijuegos',
          fontSize: playful ? 28 : 18,
          letterSpacing: playful ? 1.5 : 0.3,
          textAlign: playful ? TextAlign.center : TextAlign.start,
        ),
        const SizedBox(height: 12),
      ],
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.92,
        children: [
          for (final (i, game) in games.indexed)
            _MiniGameTile(
              juego: game.id,
              title: game.displayName,
              color: PlayfulColors.cycle[i % PlayfulColors.cycle.length],
              cover: game is LevelGameModule ? game.cover : null,
              level: game is LevelGameModule
                  ? state.minigameLevel(game.id)
                  : null,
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
        ],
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
      confirmLabel: 'Desbloquear',
      cancelLabel: 'Ahora no',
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
      title: 'No se pudo desbloquear',
      message: MensajesServidor.de(
        r['reason'] as String?,
        r['reason'] == 'no_talentos'
            ? 'Te faltan $talentos. Gánalos en paradas, misiones y minijuegos.'
            : 'Intenta de nuevo en un rato.',
      ),
    );
  }
}
