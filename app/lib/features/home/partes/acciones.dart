// Inicio: lo que hacen los botones (abrir pantallas, dar de comer,
// gestos, misiones, actualización) y el ánimo de la ovejita.
part of '../home_screen.dart';

extension _HomeAcciones on _HomeScreenState {
  Future<void> _contarMensajes() async {
    final s = await SinLeer.pedir(context);
    if (!mounted) return;
    final n = await avisosSinLeer(context);
    if (mounted) {
      _redibujar(() {
        _sinLeer = s;
        _avisos = n;
      });
    }
  }

  Future<void> _checkUpdate() async {
    if (_HomeScreenState._updateChecked) return;
    _HomeScreenState._updateChecked = true;
    try {
      final release = await UpdateService(widget.state.client).check();
      if (release != null && mounted) await showUpdateDialog(context, release);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'home_screen.checkUpdate');
    }
  }

  /// Al volver la conexión: los premios de lo que se jugó sin internet.
  Future<void> _premiosLlegaron() async {
    final p = widget.state.premiosRecibidos.value;
    if (p == null || !mounted) return;
    widget.state.premiosRecibidos.value = null;
    _despertar(conCara: false);
    _setMoodFor(MascotMood.celebrating, const Duration(seconds: 3));
    await showGameDialog(
      context,
      title: Interfaz.t(
        'home.acciones.llegaron_tus_premios',
        '¡Llegaron tus premios!',
      ),
      message: p.partidas == 1
          ? Interfaz.t(
              'home.acciones.lo_que_ganaste_jugando_sin_conexion',
              'Lo que ganaste jugando sin conexión ya es tuyo.',
            )
          : Interfaz.f(
              'home.acciones.lo_que_ganaste_en_partidas_sin',
              'Lo que ganaste en {1} partidas sin conexión ya es tuyo.',
              [p.partidas],
            ),
      picture: RewardRow(
        steps: p.steps,
        espigas: p.espigas,
        talentos: p.talentos,
        lamps: p.lamps,
        alignment: MainAxisAlignment.center,
        size: 24,
      ),
      confirmLabel: Interfaz.t('home.acciones.genial', '¡Genial!'),
    );
  }

  /// Muestra una expresión por un rato y vuelve a la de siempre.
  void _setMoodFor(MascotMood mood, Duration duration) {
    _moodTimer?.cancel();
    _redibujar(() => _mood = mood);
    _moodTimer = Timer(duration, () {
      if (mounted) _redibujar(() => _mood = null);
    });
  }

  /// Expresión de siempre: dormida de noche; triste si pasó mucho sin comer
  /// y con hambre si la panza se está vaciando.
  MascotMood _restingMood(Mascot mascot) {
    if (_dormida) return MascotMood.sleeping;
    final rules = widget.state.config.hunger;
    final hunger = mascot.hungerAt(DateTime.now(), rules);
    if (hunger >= rules.sadFrom) return MascotMood.sad;
    if (hunger >= rules.hungryFrom) return MascotMood.hungry;
    return MascotMood.idle;
  }

  /// Cada vez que se vuelve al juego de noche, la encuentra dormida.
  void _dormirSiEsDeNoche() {
    if (!mounted || !Reacciones.esHoraDeDormir(DateTime.now())) return;
    _moodTimer?.cancel();
    _redibujar(() {
      _dormida = true;
      _mood = null;
    });
  }

  /// La despierta (se sorprende un momento) si estaba dormida.
  void _despertar({bool conCara = true}) {
    if (!_dormida) return;
    _redibujar(() => _dormida = false);
    if (conCara) _setMoodFor(Reacciones.despierta, const Duration(seconds: 2));
  }

  Future<void> _loadMissions() async {
    try {
      final list = await MissionsRepository(widget.state.client).today();
      if (mounted) {
        _redibujar(() => _claimable = list.where((m) => m.claimable).length);
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'home_screen.loadMissions');
    }
  }

  Future<void> _feed() async {
    _despertar(conCara: false);
    _redibujar(() => _feeding = true);
    final error = await widget.state.feedMascot();
    if (!mounted) return;
    _redibujar(() => _feeding = false);
    if (error == null) {
      unawaited(Sonidos.instance.tocar('comer'));
      _setMoodFor(MascotMood.eating, const Duration(milliseconds: 2200));
      _moodTimer = Timer(const Duration(milliseconds: 2200), () {
        if (mounted) _setMoodFor(MascotMood.happy, const Duration(seconds: 2));
      });
      unawaited(_loadMissions());
    } else {
      showGameToast(context, error);
      if (error.contains('llena')) {
        _setMoodFor(MascotMood.happy, const Duration(seconds: 2));
      }
    }
  }

  /// Gestos: ventana con la ovejita para probarlos uno por uno.
  Future<void> _showMoods() async {
    _despertar(conCara: false);
    await mostrarGestos(context, widget.state.mascot!);
  }

  /// Abre una sección. Antes se fija que esté todo lo necesario: si hace
  /// falta conexión ([conexion]) o recursos que no se descargaron
  /// ([recursos]), avisa en lugar de abrir algo a medias.
  Future<void> _open(
    Widget screen, {
    bool recursos = true,
    bool conexion = false,
  }) async {
    if (conexion && widget.state.offline) {
      await mostrarAvisoConexion(
        context,
        mensaje: Interfaz.t(
          'home.acciones.esto_se_juega_con_conexion_a',
          'Esto se juega con conexión a internet. Mientras tanto, puedes seguir con la aventura y los minijuegos.',
        ),
      );
      return;
    }
    if (recursos && !await asegurarRecursos(context)) return;
    if (!mounted) return;
    _despertar(conCara: false);
    await Navigator.of(context)
        .push(RutaServidor<void>(builder: (_) => screen));
    unawaited(Musica.instance.volverAlFondo());
    if (mounted) {
      unawaited(_loadMissions());
      unawaited(widget.state.loadWallet());
      unawaited(_contarMensajes());
      _cargarServidor();
      _refrescoJugar.value++;
    }
  }

  /// Misiones: al tocar una, lleva a donde se cumple.
  Future<void> _abrirMisiones() async {
    _despertar(conCara: false);
    final kind = await Navigator.of(context)
        .push<String>(RutaServidor(builder: (_) => const MissionsScreen()));
    if (!mounted) return;
    unawaited(_loadMissions());
    switch (kind) {
      case null:
        return;
      case 'feed':
        await _feed();
      case 'bible':
        // Un capítulo al azar que todavía no leyó, con su temporizador.
        await _open(const LecturaLamparaScreen(), recursos: false);
      case 'stop':
        await _open(const WorldMapScreen());
      case 'play':
        await _irAMinijuegos();
      case final String k when k.startsWith('trivia'):
        await _abrirTrivia();
    }
  }

  /// La Trivia (la misma que el recuadro de modos).
  Future<void> _abrirTrivia() async {
    final state = widget.state;
    final trivia = GameRegistry.available(
      config: state.config,
      ageGroup: state.ageGroup,
    ).where((g) => g.id == 'trivia').firstOrNull;
    if (trivia == null) return;
    await _open(
      Builder(
        builder: (context) => trivia.buildScreen(
          context,
          config: state.config.games[trivia.id]?.config ?? const {},
        ),
      ),
      conexion: true,
    );
  }
}
