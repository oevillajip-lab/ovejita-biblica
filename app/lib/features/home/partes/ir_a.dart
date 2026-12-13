// Inicio: llevar a cualquier lugar del juego desde el servidor (avisos,
// guías y notificaciones). Ver la lista en docs/servidor-control.md.
part of '../home_screen.dart';

extension _HomeIrA on _HomeScreenState {
  /// [destino]: «biblia», «rebano», «nombre», «zona:egipto»,
  /// «juego:honda», «enlace:https://…»… Lo que no conoce, no hace nada.
  Future<void> _irA(String destino) async {
    final state = widget.state;
    // Un aviso o una notificación que lleva a la liga, a un desafío o al
    // rebaño sin buena conexión: solo avisa.
    if (SoloEnLinea.necesita(destino) && !await state.enLinea()) {
      if (mounted) SoloEnLinea.avisar(context);
      return;
    }
    if (!mounted) return;
    final (clave, valor) = switch (destino.indexOf(':')) {
      -1 => (destino.trim(), ''),
      final i => (destino.substring(0, i).trim(), destino.substring(i + 1)),
    };
    switch (clave) {
      case 'inicio':
        return;
      case 'comer':
        await _feed();
      case 'lampara' || 'leer':
        await _open(const LecturaLamparaScreen(), recursos: false);
      case 'mapa' || 'aventura':
        await _open(const WorldMapScreen());
      case 'logro':
        // La medalla (o las medallas) del aviso, en su grupo.
        await _open(
          AchievementsScreen(abrir: Destinos.partir(destino).$2),
          recursos: false,
        );
      case 'accesorio':
        // El armario, en la sección de ese accesorio y sobre él.
        await _open(WardrobeScreen(mostrar: valor.isEmpty ? null : valor));
      case 'amistad':
        // La solicitud, para aceptarla o rechazarla.
        await _open(
          PlayersScreen(solicitud: valor.isEmpty ? null : valor),
          recursos: false,
        );
      case 'desafio':
        await _open(
          DesafiosScreen(abrir: int.tryParse(valor)),
          recursos: false,
        );
      case 'rebano_invitacion' || 'rebano_solicitud':
        await _open(const RebanoScreen(), recursos: false);
      case 'zona':
        final z = AdventureMap.cached?.zoneIndex(valor) ?? -1;
        await _open(
          z >= 0 ? AdventureScreen(initialZone: z) : const WorldMapScreen(),
        );
      case 'minijuegos' || 'jugar':
        await _irAMinijuegos();
      case 'trivia':
        await _abrirTrivia();
      case 'juego':
        await _abrirJuegoPorId(valor);
      case 'ruleta' || 'girar':
        await _open(const RouletteScreen(), conexion: true);
      case 'misiones':
        await _abrirMisiones();
      case 'jugadores':
        await _open(const PlayersScreen(), recursos: false);
      case 'mensajes':
        await _open(const MensajesScreen(rebano: false), recursos: false);
      case 'mensajes_rebano':
        await _open(const MensajesScreen(rebano: true), recursos: false);
      case 'liga' || 'ranking' || 'ligas':
        await _open(const LigaScreen(), recursos: false);
      case 'ranking_rebanos':
        await _open(const RankingScreen(soloRebanos: true), recursos: false);
      case 'liga_sabiduria':
        await _open(const LigaSabiduriaScreen(), recursos: false);
      case 'tienda':
        await _open(const TiendaScreen());
      case 'intercambios':
        await _open(const IntercambiosScreen(), recursos: false);
      case 'nombre':
        await _open(
          ProfileScreen(state: state, cambiarNombre: true),
          recursos: false,
        );
      case 'voz':
        await _open(const VozScreen(), recursos: false);
      case 'donar':
        await _open(const DonacionesScreen(), recursos: false);
      case 'guia':
        await _open(const GuiaCompletaScreen(), recursos: false);
      case 'info':
        await _open(const InfoScreen(), recursos: false);
      case 'padres':
        await _open(const PadresScreen(), recursos: false);
      case 'enlace':
        await _abrirEnlace(valor);
      default:
        // Los mismos de la barra de abajo: armario, rebano, album,
        // historias, biblia, amigos, desafios, logros, avisos, perfil,
        // temas, ajustes…
        final d = _destino(clave);
        d?.accion();
    }
  }

  /// Un minijuego por su id (con su candado y sus avisos de siempre).
  Future<void> _abrirJuegoPorId(String id) async {
    final config = widget.state.config;
    final game = GameRegistry.available(
      config: config,
      ageGroup: widget.state.ageGroup,
    ).where((g) => g.id == id).firstOrNull;
    if (game == null) {
      showGameToast(
        context,
        Interfaz.t(
          'home.ir_a.ese_juego_no_esta_disponible',
          'Ese juego no está disponible ahora.',
        ),
      );
      return;
    }
    await _abrirJuego(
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
    );
  }

  Future<void> _abrirEnlace(String enlace) async {
    var abrio = false;
    try {
      final uri = Uri.tryParse(enlace);
      if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
        abrio = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'inicio.abrirEnlace');
    }
    if (!abrio && mounted) {
      showGameToast(
        context,
        Interfaz.t(
          'home.ir_a.no_se_pudo_abrir_el_enlace',
          'No se pudo abrir el enlace.',
        ),
      );
    }
  }
}
