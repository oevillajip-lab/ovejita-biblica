import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_dialog.dart';

import '../../core/app_state.dart';
import '../../core/profile/age_group.dart';
import '../../core/mascot/mascot.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/modules/game_module.dart';
import '../../core/modules/game_registry.dart';
import '../../core/progress/player_level.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/diseno.dart';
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
import '../bible/lectura_lampara_screen.dart';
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
import '../../core/errores/errores.dart';
import '../../core/config/remote_config.dart';
import '../../core/servidor/etiqueta_evento.dart';
import '../../core/servidor/eventos.dart';
import '../../core/servidor/mensajes_servidor.dart';
import '../eventos/maraton_screen.dart';
import '../desafio/insignia.dart';
import '../cumple/cumple.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/guias/guias.dart';
import '../../core/servidor/reloj.dart';
import '../../core/servidor/desbloqueos.dart';
import '../reloj/hora_incorrecta_screen.dart';
import '../bible/compartir/versiculo_dia.dart';

part 'partes/acciones.dart';
part 'partes/avisos_servidor.dart';
part 'partes/secciones.dart';
part 'widgets/botones.dart';
part 'widgets/contadores.dart';
part 'widgets/tarjetas.dart';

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
  /// Para las partes que están en otros archivos
  /// (setState solo se puede llamar desde la propia clase).
  void _redibujar(VoidCallback cambio) => setState(cambio);

  MascotMood? _mood = MascotMood.greeting;

  /// De noche aparece dormida (reacciones.json) hasta que la tocas, le das
  /// de comer o entras a jugar.
  bool _dormida = false;
  late final AppLifecycleListener _vida;
  bool _feeding = false;
  int _claimable = 0;

  /// Para llevar la pantalla a los minijuegos (misión «Juega partidas»).
  final _scroll = ScrollController();
  final _llaveMinijuegos = GlobalKey();

  /// Vuelve a mirar eventos y avisos del servidor cada pocos minutos.
  Timer? _relojServidor;

  /// Guías de avisos que ya se abrieron solas en esta sesión.
  final Set<int> _avisosAbiertos = {};

  /// La pantalla de «hora incorrecta» está abierta.
  bool _horaMal = false;

  /// Última racha avisada (para no repetir el aviso cada 5 minutos).
  int? _rachaAvisada;

  /// Mensajes sin leer (el numerito del botón Rebaño).
  SinLeer _sinLeer = const SinLeer();

  /// Avisos sin leer (el numerito de la campanita).
  int _avisos = 0;

  Timer? _moodTimer;

  @override
  void initState() {
    super.initState();
    widget.state.premiosRecibidos.addListener(_premiosLlegaron);
    _vida = AppLifecycleListener(onResume: _dormirSiEsDeNoche);
    // Versículo del día (una vez por día), después de las otras ventanas.
    unawaited(
      Future<void>.delayed(const Duration(seconds: 3), () {
        if (mounted) return mostrarVersiculoDelDia(context);
      }),
    );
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
      // ¿Hoy cumple? Festejo una vez por año.
      if (mounted) unawaited(festejarSiEsCumple(context, widget.state));
      // Eventos, avisos y textos del servidor.
      if (mounted) {
        _cargarServidor();
        _relojServidor = Timer.periodic(
          const Duration(minutes: 5),
          (_) => _cargarServidor(),
        );
      }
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
            } else if (t.startsWith('friend')) {
              _open(const PlayersScreen(), recursos: false);
            } else if (t == 'servidor' || t == 'cumple') {
              _open(const AvisosScreen(), recursos: false);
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

  @override
  void dispose() {
    widget.state.premiosRecibidos.removeListener(_premiosLlegaron);
    _vida.dispose();
    _moodTimer?.cancel();
    _scroll.dispose();
    _relojServidor?.cancel();
    super.dispose();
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
    final modos = _modos(state, trivia);
    final playful = AppStyleData.of(context).isPlayful;

    // El botón atrás del teléfono vuelve a la portada en lugar de cerrar la app.
    return AyudaAlEntrar(
      clave: 'inicio',
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) state.backToCover();
        },
        child: Scaffold(
          body: AppBackground(
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, box) => ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  children: [
                    ..._cabecera(state, mascot),
                    // Recursos del juego que faltan descargar.
                    const RecursosBarra(),
                    if (state.offline)
                      _SinConexionChip(pending: state.pendingCount),
                    // Avisos y eventos que manda el servidor.
                    _avisosServidor(),
                    _ovejaYBotones(mascot, box, playful),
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
                    ..._amigosMisionesLogros(),
                    ..._modosDeJuego(state, modos, playful),
                    ..._minijuegos(state, mascot, games, playful),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
