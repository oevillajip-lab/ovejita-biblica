import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_dialog.dart';

import '../../core/app_state.dart';
import '../../core/profile/age_group.dart';
import '../../core/mascot/mascot.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/modules/game_registry.dart';
import '../../core/progress/player_level.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/economy_icons.dart';
import '../../core/ui/numeros.dart';
import '../../core/update/update_service.dart';
import '../update/update_dialog.dart';
import '../../core/ui/scene_text.dart';
import '../../core/ui/player_avatar.dart';
import '../../games/mas_juegos.dart';
import '../achievements/achievements_screen.dart';
import '../album/album_screen.dart';
import '../../core/accessories/accessory_catalog.dart';
import '../../core/content/juegos_datos.dart';
import '../../core/content/story_catalog.dart';
import '../../core/push/push_service.dart';
import '../adventure/adventure_map.dart';
import '../players/players_screen.dart';
import '../desafio/desafios_screen.dart';
import '../desafio/liga.dart';
import '../avisos/avisos_screen.dart';
import '../rebano/mensajes.dart';
import '../rebano/rebano_screen.dart';
import '../story/story_picker_screen.dart';
import '../wardrobe/wardrobe_screen.dart';
import '../adventure/world_map_screen.dart';
import '../bible/bible_screen.dart';
import '../../core/ui/game_image.dart';
import '../profile/profile_screen.dart';
import '../roulette/roulette_screen.dart';
import '../mascot/mascot_avatar.dart';
import '../missions/missions_repository.dart';
import '../missions/missions_screen.dart';
import '../settings/settings_screen.dart';
import '../../core/resources/recursos.dart';
import '../../core/resources/recursos_barra.dart';
import '../../core/ui/rewards.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/mascot/reacciones.dart';
import '../mascot/gestos_ventana.dart';
import '../../core/sound/sonidos.dart';
import '../../core/sound/musica.dart';

/// Pantalla principal: nivel, Espigas y Talentos arriba; la ovejita con su
/// panza para darle de comer; misiones, logros y los juegos disponibles para
/// su rango de edad. Colorida para niños, minimalista para jóvenes y adultos.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.state});

  final AppState state;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  MascotMood? _mood = MascotMood.greeting;

  /// De noche aparece dormida (reacciones.json) hasta que la tocas, le das
  /// de comer o entras a jugar.
  bool _dormida = false;
  late final AppLifecycleListener _vida;
  bool _feeding = false;
  int _claimable = 0;

  /// Mensajes sin leer (el numerito del botón Rebaño).
  SinLeer _sinLeer = const SinLeer();

  /// Avisos sin leer (el numerito de la campanita).
  int _avisos = 0;

  Future<void> _contarMensajes() async {
    final s = await SinLeer.pedir(context);
    if (!mounted) return;
    final n = await avisosSinLeer(context);
    if (mounted) {
      setState(() {
        _sinLeer = s;
        _avisos = n;
      });
    }
  }

  Timer? _moodTimer;

  @override
  void initState() {
    super.initState();
    widget.state.premiosRecibidos.addListener(_premiosLlegaron);
    _vida = AppLifecycleListener(onResume: _dormirSiEsDeNoche);
    // Música de fondo según la edad (niños hasta 11 años).
    unawaited(Musica.instance.fondo(ninos: widget.state.ageGroup.isKid));
    // Escudos y frases de los modos (contenido): al llegar se redibuja.
    unawaited(
      JuegosDatos.load().then((_) {
        if (mounted) setState(() {});
      }),
    );
    if (Reacciones.esHoraDeDormir(DateTime.now())) {
      _dormida = true;
      _mood = null;
    } else {
      _setMoodFor(MascotMood.greeting, const Duration(seconds: 3));
    }
    _loadMissions();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_contarMensajes());
      _checkUpdate();
      // Deja listo el mapa de Aventura en memoria.
      if (mounted) unawaited(AdventureMap.warmUp(context));
      unawaited(StoryCatalog.load());
      // Accesorios: lista del servidor (las imágenes se bajan al ganarlos).
      unawaited(AccessoryCatalog.load());
      unawaited(
        PushService.start(
          onOpen: (data) {
            if (!mounted) return;
            final t = '${data['type'] ?? ''}';
            if (t == 'desafio') {
              _open(const DesafiosScreen(), recursos: false);
            } else if (t == 'rebano' ||
                (t == 'mensaje' && data['canal'] == 'rebano')) {
              _open(const RebanoScreen(), recursos: false);
            } else if (t == 'mensaje') {
              _open(const MensajesScreen(rebano: false), recursos: false);
            } else if (t.startsWith('duel') || t.startsWith('friend')) {
              _open(const PlayersScreen(), recursos: false);
            }
          },
          onForeground: (title, body, data) {
            if (!mounted || title.isEmpty) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  body.isEmpty ? title : '$title\n$body',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                action: '${data['type'] ?? ''}'.isEmpty
                    ? null
                    : SnackBarAction(
                        label: 'Ver',
                        onPressed: () =>
                            _open(const PlayersScreen(), recursos: false),
                      ),
              ),
            );
          },
        ),
      );
    });
  }

  /// Una vez por sesión: si hay una versión publicada más nueva, muestra el
  /// cartel de actualización.
  static bool _updateChecked = false;
  Future<void> _checkUpdate() async {
    if (_updateChecked) return;
    _updateChecked = true;
    try {
      final release = await UpdateService(widget.state.client).check();
      if (release != null && mounted) await showUpdateDialog(context, release);
    } catch (_) {}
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
      title: '¡Llegaron tus premios!',
      message: p.partidas == 1
          ? 'Lo que ganaste jugando sin conexión ya es tuyo.'
          : 'Lo que ganaste en ${p.partidas} partidas sin conexión ya es tuyo.',
      picture: RewardRow(
        steps: p.steps,
        espigas: p.espigas,
        talentos: p.talentos,
        lamps: p.lamps,
        alignment: MainAxisAlignment.center,
        size: 24,
      ),
      confirmLabel: '¡Genial!',
    );
  }

  @override
  void dispose() {
    widget.state.premiosRecibidos.removeListener(_premiosLlegaron);
    _vida.dispose();
    _moodTimer?.cancel();
    super.dispose();
  }

  /// Muestra una expresión por un rato y vuelve a la de siempre.
  void _setMoodFor(MascotMood mood, Duration duration) {
    _moodTimer?.cancel();
    setState(() => _mood = mood);
    _moodTimer = Timer(duration, () {
      if (mounted) setState(() => _mood = null);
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
    setState(() {
      _dormida = true;
      _mood = null;
    });
  }

  /// La despierta (se sorprende un momento) si estaba dormida.
  void _despertar({bool conCara = true}) {
    if (!_dormida) return;
    setState(() => _dormida = false);
    if (conCara) _setMoodFor(Reacciones.despierta, const Duration(seconds: 2));
  }

  Future<void> _loadMissions() async {
    try {
      final list = await MissionsRepository(widget.state.client).today();
      if (mounted) {
        setState(() => _claimable = list.where((m) => m.claimable).length);
      }
    } catch (_) {}
  }

  Future<void> _feed() async {
    _despertar(conCara: false);
    setState(() => _feeding = true);
    final error = await widget.state.feedMascot();
    if (!mounted) return;
    setState(() => _feeding = false);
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
        mensaje:
            'Esto se juega con conexión a internet. Mientras tanto, puedes '
            'seguir con la aventura y los minijuegos.',
      );
      return;
    }
    if (recursos && !await asegurarRecursos(context)) return;
    if (!mounted) return;
    _despertar(conCara: false);
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    unawaited(Musica.instance.volverAlFondo());
    if (mounted) {
      unawaited(_loadMissions());
      unawaited(widget.state.loadWallet());
      unawaited(_contarMensajes());
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final mascot = state.mascot!;
    final config = state.config;
    final names = config.economy;
    final allGames = GameRegistry.available(
      config: config,
      ageGroup: state.ageGroup,
    );
    // La trivia va en los modos de juego; el resto, en minijuegos.
    final trivia = allGames.where((g) => g.id == 'trivia').firstOrNull;
    final games = allGames.where((g) => g.id != 'trivia').toList();
    // Modos de juego (pequeños, en una fila debajo de la liga).
    final modos = <Widget>[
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
          onTap: () => _open(
            Builder(
              builder: (context) => trivia.buildScreen(
                context,
                config: config.games[trivia.id]?.config ?? const {},
              ),
            ),
            conexion: true,
          ),
        ),
      ],
    ];
    final playful = AppStyleData.of(context).isPlayful;

    // El botón atrás del teléfono vuelve a la portada en lugar de cerrar la app.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) state.backToCover();
      },
      child: Scaffold(
        body: AppBackground(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  Row(
                    children: [
                      Semantics(
                        label: 'Mi perfil',
                        button: true,
                        child: GestureDetector(
                          onTap: () => _open(
                            ProfileScreen(state: state),
                            recursos: false,
                          ),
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
                        onTap: () =>
                            _open(const AvisosScreen(), recursos: false),
                      ),
                      const SizedBox(width: 8),
                      _RoundButton(
                        icon: Icons.settings_outlined,
                        tooltip: 'Ajustes',
                        onTap: () => _open(
                          SettingsScreen(state: state),
                          recursos: false,
                        ),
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
                  // Recursos del juego que faltan descargar.
                  const RecursosBarra(),
                  if (state.offline)
                    _SinConexionChip(pending: state.pendingCount),
                  Row(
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
                            onTap: () =>
                                _open(const RebanoScreen(), recursos: false),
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
                                  : _setMoodFor(
                                      MascotMood.happy,
                                      const Duration(seconds: 2),
                                    ),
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
                            onTap: () =>
                                _open(const BibleScreen(), recursos: false),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _BellyCard(
                    hunger: mascot.hungerAt(DateTime.now(), config.hunger),
                    rules: config.hunger,
                    espigas: state.espigas,
                    foodName: names.food,
                    busy: _feeding,
                    onFeed: _feed,
                  ),
                  const SizedBox(height: 14),
                  // Amigos bien a la vista: jugadores, solicitudes y desafíos.
                  AppButton(
                    label: 'Amigos y desafíos',
                    color: PlayfulColors.blue,
                    icon: const Icon(Icons.groups_rounded),
                    onPressed: () =>
                        _open(const PlayersScreen(), recursos: false),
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
                              onPressed: () => _open(
                                const MissionsScreen(),
                                recursos: false,
                              ),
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
                          onPressed: () => _open(
                            const AchievementsScreen(),
                            recursos: false,
                          ),
                        ),
                      ),
                    ],
                  ),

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
                  // Aventura, ¡A girar! y Trivia, uno al lado del otro.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, modo) in modos.indexed) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(
                          child: AspectRatio(
                            aspectRatio: modos.length >= 3 ? 0.92 : 1.3,
                            child: modo,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 22),
                  if (games.isNotEmpty) ...[
                    SceneText(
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
                          title: game.displayName,
                          color: PlayfulColors
                              .cycle[i % PlayfulColors.cycle.length],
                          cover: game is LevelGameModule ? game.cover : null,
                          level: game is LevelGameModule
                              ? state.minigameLevel(game.id)
                              : null,
                          picture: MascotAvatar(
                            characterId: mascot.characterId,
                            mood: game.cardMood,
                            size: 70,
                          ),
                          onTap: () => _open(
                            Builder(
                              builder: (context) => game.buildScreen(
                                context,
                                config:
                                    config.games[game.id]?.config ?? const {},
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta chica de minijuego (grilla de 2 columnas).
class _MiniGameTile extends StatelessWidget {
  const _MiniGameTile({
    required this.title,
    required this.color,
    required this.picture,
    required this.onTap,
    this.cover,
    this.level,
  });

  final String title;
  final Color color;
  final Widget picture;
  final VoidCallback onTap;
  final String? cover;
  final int? level;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: PlayfulColors.outline, width: 3),
          boxShadow: const [
            BoxShadow(color: Color(0x33000000), offset: Offset(0, 4)),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (cover != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image(
                        image: Recursos.instance.imagen('assets/juegos/$cover'),
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                      ),
                    )
                  else
                    picture,
                  if (level != null)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: PlayfulColors.outline,
                            width: 2,
                          ),
                        ),
                        child: Text(
                          'Nv $level',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SceneText(title, fontSize: 16, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// Borde de las tarjetas según el estilo.
BoxDecoration _cardDecoration(bool playful, {double radius = 30}) =>
    BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: playful ? PlayfulColors.outline : AppColors.goldSoft,
        width: playful ? 3 : 1,
      ),
    );

/// Nivel con su nombre ("Peregrino"), los Pasos y la barrita al próximo nivel.
class _LevelPill extends StatelessWidget {
  const _LevelPill({
    required this.level,
    required this.name,
    required this.stepsName,
  });

  final PlayerLevel level;
  final String name;
  final String stepsName;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Tooltip(
      message:
          'Faltan ${level.toNext} $stepsName para el nivel ${level.level + 1}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
        decoration: _cardDecoration(playful),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: playful ? PlayfulColors.purple : Colors.white,
                border: Border.all(
                  color: playful ? PlayfulColors.outline : AppColors.gold,
                  width: playful ? 2.5 : 1,
                ),
              ),
              child: Text(
                '${level.level}',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: playful ? Colors.white : AppColors.gold,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: level.progress,
                            minHeight: 8,
                            backgroundColor: AppColors.apagado,
                            color: playful
                                ? PlayfulColors.purple
                                : AppColors.gold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${level.steps}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const PasosIcon(size: 13, color: AppColors.textSecondary),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Contador con ícono (Espigas, Talentos).
class _Counter extends StatelessWidget {
  const _Counter({
    required this.icon,
    required this.value,
    required this.label,
  });

  final Widget icon;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Semantics(
      label: '$value $label',
      child: Tooltip(
        message: label,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
          decoration: _cardDecoration(playful),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              const SizedBox(width: 6),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    numeroCorto(value),
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lámparas para jugar: cuántas hay y cuánto falta para la próxima.
/// Tocarla explica cómo se consiguen.
class _LampCounter extends StatefulWidget {
  const _LampCounter({required this.state});

  final AppState state;

  @override
  State<_LampCounter> createState() => _LampCounterState();
}

class _LampCounterState extends State<_LampCounter> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _explain() {
    final state = widget.state;
    final wait = state.nextLampIn;
    final reads = state.ageGroup.leeBiblia;
    showGameDialog(
      context,
      picture: const LamparaIcon(size: 64),
      title: 'Lámparas: ${state.lamps} de ${AppState.lampsMax}',
      message:
          'Cada partida usa una Lámpara. '
          '${wait == null ? 'Están todas encendidas.' : 'La próxima se enciende en ${(wait.inSeconds / 60).ceil()} min.'}\n\n'
          'Se enciende una cada 30 minutos. También puedes ganar más '
          '${reads ? 'leyendo capítulos de la Biblia' : 'mirando historias'} '
          '(varias por día, cada vez una distinta), con algunas misiones y, '
          'a veces, aparece una lamparita mientras juegas.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final state = widget.state;
    final lamps = state.lamps;
    final wait = state.nextLampIn;
    return Semantics(
      label: '$lamps Lámparas',
      button: true,
      child: GestureDetector(
        onTap: _explain,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 3, 12, 3),
          decoration: _cardDecoration(playful),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              LamparaIcon(size: 30, lit: lamps > 0),
              const SizedBox(width: 4),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$lamps/${AppState.lampsMax}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      height: 1.1,
                    ),
                  ),
                  if (wait != null)
                    Text(
                      '${(wait.inSeconds / 60).ceil()} min',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                        height: 1.1,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Material(
      color: playful ? PlayfulColors.blue : Colors.white,
      shape: CircleBorder(
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon, color: playful ? Colors.white : AppColors.gold),
        onPressed: onTap,
      ),
    );
  }
}

/// Panza de la ovejita: cuánto comió y el botón para darle de comer (cada
/// comida cuesta varias espigas y la llena).
class _BellyCard extends StatelessWidget {
  const _BellyCard({
    required this.hunger,
    required this.rules,
    required this.espigas,
    required this.foodName,
    required this.busy,
    required this.onFeed,
  });

  final int hunger;
  final HungerRules rules;
  final int espigas;
  final String foodName;
  final bool busy;
  final VoidCallback onFeed;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final full = 100 - hunger;
    final color = full >= 60
        ? PlayfulColors.green
        : full >= 30
        ? PlayfulColors.yellow
        : PlayfulColors.red;
    final label = hunger >= rules.sadFrom
        ? 'Está triste: ¡tiene hambre!'
        : hunger >= rules.hungryFrom
        ? '¡Tiene hambre!'
        : full >= 90
        ? '¡Panza llena!'
        : full >= 60
        ? 'Comió bien'
        : 'Un poco de hambre';
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: _cardDecoration(playful, radius: 22),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Panza',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: full / 100,
                    minHeight: 12,
                    backgroundColor: AppColors.apagado,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 150,
            child: AppButton(
              label: 'Comer · ${rules.mealCost}',
              compact: true,
              color: PlayfulColors.green,
              busy: busy,
              icon: const EspigaIcon(size: 22),
              onPressed: espigas >= rules.mealCost && full < 100
                  ? onFeed
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: PlayfulColors.red,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 2.5),
    ),
    child: Text(
      '$count',
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w700,
        fontSize: 13,
      ),
    ),
  );
}

class _NameTag extends StatelessWidget {
  const _NameTag({required this.name, required this.playful});

  final String name;
  final bool playful;

  @override
  Widget build(BuildContext context) {
    if (!playful) {
      return Text(
        name,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      decoration: _cardDecoration(true, radius: 14),
      child: Text(
        name,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: PlayfulColors.outline,
        ),
      ),
    );
  }
}

/// Tarjeta de un modo de juego: color fuerte con texto blanco y contorno.
class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.title,
    required this.subtitle,
    this.icon,
    this.picture,
    required this.color,
    required this.onTap,
    this.compacto = false,
    this.clave,
    this.fraseClave = 'frase',
  }) : assert(icon != null || picture != null);

  /// Modo del contenido (juegos.json, «modos»): si tiene escudo, el
  /// recuadro chico muestra el escudo grande (ya trae el nombre) y debajo
  /// una frase corta. Se cambian sin compilar.
  final String? clave;

  /// Qué frase usar del contenido («frase» o «frase_chicos»).
  final String fraseClave;

  /// Chico, para la fila de tres: sin subtítulo y con letra más chica.
  final bool compacto;

  final String title;
  final String subtitle;
  final IconData? icon;

  /// Dibujo en lugar del ícono (el emblema de la liga en Desafíos).
  final Widget? picture;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final bg = playful ? color : Colors.white;
    final fg = playful ? Colors.white : AppColors.textPrimary;
    final datos = clave == null ? null : JuegosDatos.mapa('modos')[clave];
    final escudo = datos is Map ? datos['imagen'] as String? : null;
    if (compacto && escudo != null) {
      final frase =
          (datos as Map)[fraseClave] as String? ?? datos['frase'] as String?;
      return _conEscudo(context, playful, bg, escudo, frase ?? subtitle);
    }
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.all(compacto ? 10 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (picture case final dibujo?)
                    SizedBox(width: 44, height: 44, child: dibujo)
                  else
                    Icon(
                      icon,
                      size: compacto ? 30 : 36,
                      color: playful ? Colors.white : AppColors.gold,
                    ),
                  const Spacer(),
                  // Chico: el título entra en una línea (se achica si hace
                  // falta) y no lleva subtítulo.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: playful
                        ? SceneText(
                            title,
                            fontSize: compacto ? 17 : 20,
                            textAlign: TextAlign.start,
                          )
                        : Text(
                            title,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: compacto ? 15 : 17,
                              fontWeight: FontWeight.w700,
                              color: fg,
                            ),
                          ),
                  ),
                  if (!compacto)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: playful ? Colors.white : AppColors.textSecondary,
                        shadows: playful
                            ? const [
                                Shadow(
                                  color: PlayfulColors.outline,
                                  blurRadius: 2,
                                  offset: Offset(0, 1),
                                ),
                              ]
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

extension on _ModeTile {
  /// Recuadro chico con escudo: el escudo centrado ocupando casi todo y la
  /// frase en una línea, chica y fina (se achica si no entra).
  Widget _conEscudo(
    BuildContext context,
    bool playful,
    Color bg,
    String escudo,
    String frase,
  ) => Semantics(
    button: true,
    label: '$title. $frase',
    child: Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
          child: Column(
            children: [
              Expanded(child: ExcludeSemantics(child: GameImage(escudo))),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  frase,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: playful ? FontWeight.w700 : FontWeight.w300,
                    color: playful ? Colors.white : AppColors.textSecondary,
                    shadows: playful
                        ? const [
                            Shadow(
                              color: PlayfulColors.outline,
                              blurRadius: 2,
                              offset: Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Cartel grande de la liga en el inicio (Corderitos o Valientes): lleva al
/// modo Desafíos. Colorido en niños; dorado con letra blanca en el normal.
class _LigaBanner extends StatelessWidget {
  const _LigaBanner({required this.grupo, required this.onTap});

  final GrupoLiga grupo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    const blanco = Colors.white;
    final sombra = playful
        ? const [
            Shadow(
              color: PlayfulColors.outline,
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ]
        : null;
    return Material(
      color: playful ? PlayfulColors.purple : AppColors.gold,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
          child: Row(
            children: [
              // El emblema ya trae el nombre de la liga escrito.
              SizedBox(
                width: 128,
                height: 128,
                child: GameImage(grupo.emblema, semanticLabel: grupo.nombre),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    playful
                        ? const SceneText(
                            'DESAFÍOS',
                            fontSize: 26,
                            letterSpacing: 1.2,
                            textAlign: TextAlign.start,
                          )
                        : const Text(
                            'Desafíos',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: blanco,
                            ),
                          ),
                    const SizedBox(height: 4),
                    Text(
                      'Desafía, gana perlas y sube de liga',
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: blanco,
                        shadows: sombra,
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
  }
}

/// Botón redondo al costado de la ovejita (Armario, Gestos...).
class _SideButton extends StatelessWidget {
  const _SideButton({
    this.icon,
    this.imagen,
    required this.label,
    required this.color,
    required this.onTap,
    this.globo = 0,
  }) : assert(icon != null || imagen != null);

  /// Numerito rojo (mensajes sin leer).
  final int globo;

  final IconData? icon;

  /// Dibujo del juego en lugar del ícono.
  final String? imagen;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: playful ? color : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: playful
                          ? PlayfulColors.outline
                          : AppColors.goldSoft,
                      width: playful ? 3 : 1,
                    ),
                  ),
                  child: imagen != null
                      ? Padding(
                          padding: const EdgeInsets.all(3),
                          child: GameImage(imagen!),
                        )
                      : Icon(
                          icon,
                          color: playful ? Colors.white : AppColors.gold,
                          size: 26,
                        ),
                ),
                Positioned(right: -6, top: -6, child: Globo(globo)),
              ],
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Aviso suave de que se está jugando sin conexión (y cuántas partidas
/// esperan para mandarse).
class _SinConexionChip extends StatelessWidget {
  const _SinConexionChip({required this.pending});

  final int pending;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF4FF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFB9D7F5), width: 2),
        ),
        child: Row(
          children: [
            const SinConexionDibujo(size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                pending == 0
                    ? 'Estás jugando sin conexión.'
                    : pending == 1
                    ? 'Sin conexión: 1 premio te espera al conectarte.'
                    : 'Sin conexión: $pending premios te esperan al conectarte.',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
