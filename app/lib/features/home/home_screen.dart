import '../retos/retos_screen.dart';
import '../../core/guias/boton_ayuda.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_dialog.dart';
import '../../core/ui/al_volver.dart';

import '../../core/app_scope.dart';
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
import '../../core/ui/disposicion/barra_abajo.dart';
import '../../core/ui/disposicion/diseno_datos.dart';
import '../../core/ui/disposicion/pantalla_fija.dart';
import '../mascot/lista_con_ovejita.dart';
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
import '../../core/accessories/estantes.dart';
import '../mascot/estante_ventana.dart';
import '../../core/content/juegos_datos.dart';
import '../../core/content/story_catalog.dart';
import '../../core/push/aviso_notificaciones.dart';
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
import '../mascot/ovejita_escena.dart';
import '../missions/missions_repository.dart';
import '../missions/missions_screen.dart';
import '../settings/settings_screen.dart';
import '../temas/temas_screen.dart';
import '../../core/theme/temas.dart';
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
import '../../core/ui/globo_aviso.dart';
import '../adventure/adventure_screen.dart';
import '../donaciones/donaciones_screen.dart';
import '../../core/navegacion/ir_a.dart';
import '../../core/servidor/solo_en_linea.dart';
import '../desafio/ranking_screen.dart';
import '../liga/liga_screen.dart';
import '../rebano/reto/liga_sabiduria_screen.dart';
import '../wardrobe/tienda_screen.dart';
import '../intercambios/intercambios_screen.dart';
import '../niveles/niveles.dart';
import '../settings/voz_screen.dart';
import '../settings/padres_screen.dart';
import '../guia/guia_completa_screen.dart';
import '../info/info_screen.dart';

import 'package:url_launcher/url_launcher.dart';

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
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';

part 'partes/acciones.dart';
part 'partes/avisos_servidor.dart';
part 'partes/destinos.dart';
part 'partes/ir_a.dart';
part 'partes/jugar.dart';
part 'partes/secciones.dart';
part 'widgets/botones.dart';
part 'widgets/contadores.dart';
part 'widgets/tarjetas.dart';

/// Pantalla principal, entera en una pantalla (docs/diseno.md): nivel,
/// Espigas y Talentos arriba; la ovejita al medio con sus botones a los
/// costados y su panza para darle de comer; abajo la barra (Amigos,
/// Desafíos, ¡Jugar!, Misiones, Logros). Qué botón va dónde lo decide el
/// servidor. Colorida para niños, minimalista (blanca) para mayores.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.state});

  final AppState state;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with AlVolver<HomeScreen> {
  /// Para las partes que están en otros archivos
  /// (setState solo se puede llamar desde la propia clase).
  void _redibujar(VoidCallback cambio) {
    setState(cambio);
    _refrescoJugar.value++;
  }

  /// Avisa a la pantalla «¡Jugar!» (si está abierta) que se redibuje.
  final _refrescoJugar = ValueNotifier(0);

  MascotMood? _mood = MascotMood.greeting;

  /// De noche aparece dormida (reacciones.json) hasta que la tocas, le das
  /// de comer o entras a jugar.
  bool _dormida = false;
  late final AppLifecycleListener _vida;
  bool _feeding = false;
  int _claimable = 0;

  /// Vuelve a mirar eventos y avisos del servidor cada pocos minutos.
  Timer? _relojServidor;

  /// Guías de avisos que ya se abrieron solas en esta sesión.
  final Set<int> _avisosAbiertos = {};

  /// La pantalla de «hora incorrecta» está abierta.
  bool _horaMal = false;

  /// Última racha avisada (para no repetir el aviso cada 5 minutos).
  int? _rachaAvisada;

  /// Mensajes y tareas sin hacer (los numeritos de Rebaño, Amigos,
  /// Desafíos): de Pendientes, así cambian al instante en todos lados.
  SinLeer get _sinLeer => Pendientes.instancia.sinLeer;

  /// Avisos sin leer (el numerito de la campanita).
  int get _avisos => Pendientes.instancia.avisos;

  Timer? _moodTimer;

  @override
  void initState() {
    super.initState();
    IrA.abrir = _irA;
    widget.state.premiosRecibidos.addListener(_premiosLlegaron);
    Pendientes.instancia.addListener(_pendientesCambio);
    _vida = AppLifecycleListener(onResume: _dormirSiEsDeNoche);
    // Versículo del día (una vez por día), después de las otras ventanas.
    unawaited(
      Future<void>.delayed(const Duration(seconds: 3), () {
        if (mounted) return mostrarVersiculoDelDia(context);
      }),
    );
    // Qué botón va dónde (servidor): al llegar se redibuja.
    DisenoDatos.instancia.addListener(_disenoCambio);
    unawaited(DisenoDatos.cargar());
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
      PushService.permitidas.addListener(_revisarPermiso);
      unawaited(
        PushService.start(
          onOpen: (data) {
            if (!mounted) return;
            _abrirAviso(data);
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
                        label: Interfaz.t('home.home_screen.ver', 'Ver'),
                        onPressed: () => _abrirAviso(data),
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

  /// Lo que abre una notificación (al tocarla o con «Ver» si llegó con la
  /// app abierta): «ir» lleva a cualquier lugar; si no, según su tipo.
  void _abrirAviso(Map<String, dynamic> data) {
    final t = '${data['type'] ?? ''}';
    // «ir»: a cualquier lugar del juego (como los botones de los
    // avisos).
    final ir = '${data['ir'] ?? ''}';
    if (ir.isNotEmpty) {
      unawaited(_irA(ir));
    } else if (t == 'desafio' || t == 'desafio_vencido') {
      // Al resultado (con la revancha) o a mi turno.
      _open(
        DesafiosScreen(
          abrir: t == 'desafio'
              ? int.tryParse('${data['desafio_id'] ?? ''}')
              : null,
        ),
        recursos: false,
      );
    } else if (t == 'rebano' || (t == 'mensaje' && data['canal'] == 'rebano')) {
      _open(const RebanoScreen(), recursos: false);
    } else if (t == 'mensaje') {
      _open(const MensajesScreen(rebano: false), recursos: false);
    } else if (t.startsWith('friend')) {
      _open(const PlayersScreen(), recursos: false);
    } else if (t == 'donar') {
      _open(const DonacionesScreen(), recursos: false);
    } else if (t == 'mision') {
      // Misión secreta: directo a su zona en la Aventura.
      unawaited(EventosServidor.instancia.cargarMisiones(widget.state.client));
      final z = AdventureMap.cached?.zoneIndex('${data['zona'] ?? ''}') ?? -1;
      _open(z >= 0 ? AdventureScreen(initialZone: z) : const WorldMapScreen());
    } else if (t == 'servidor' || t == 'cumple') {
      _open(const AvisosScreen(), recursos: false);
    }
  }

  /// Si el teléfono no deja mostrar notificaciones, se avisa (de vez en
  /// cuando) para que no se pierda desafíos ni amistades.
  void _revisarPermiso() {
    if (mounted) unawaited(AvisoNotificaciones.revisar(context));
  }

  void _pendientesCambio() {
    if (mounted) setState(() {});
  }

  /// Se cerró cualquier pantalla abierta desde acá (también desde un aviso
  /// o un atajo): se pone al día sola.
  @override
  void alVolver() {
    unawaited(_loadMissions());
    unawaited(widget.state.loadWallet());
    unawaited(_contarMensajes());
    _cargarServidor();
    _refrescoJugar.value++;
  }

  @override
  void dispose() {
    PushService.permitidas.removeListener(_revisarPermiso);
    if (IrA.abrir == _irA) IrA.abrir = null;
    widget.state.premiosRecibidos.removeListener(_premiosLlegaron);
    Pendientes.instancia.removeListener(_pendientesCambio);
    DisenoDatos.instancia.removeListener(_disenoCambio);
    _vida.dispose();
    _moodTimer?.cancel();
    _refrescoJugar.dispose();
    _relojServidor?.cancel();
    super.dispose();
  }

  void _disenoCambio() {
    if (mounted) _redibujar(() {});
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final mascot = state.mascot!;
    final config = state.config;
    final names = config.economy;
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
            child: LayoutBuilder(
              builder: (context, pantalla) => PantallaFija(
                arriba: [
                  ..._cabecera(state, mascot),
                  // Recursos del juego que faltan descargar.
                  const RecursosBarra(),
                  if (state.offline)
                    _SinConexionChip(pending: state.pendingCount),
                  // Avisos y eventos del servidor: como mucho un cuarto de
                  // la pantalla; si son más, se mueven dentro de su lugar.
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: pantalla.maxHeight * 0.25,
                    ),
                    child: SingleChildScrollView(child: _avisosServidor()),
                  ),
                ],
                // La ovejita con sus botones y la panza, juntas y centradas
                // en el alto que queda (sin huecos entre ellas).
                cuerpo: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: LayoutBuilder(
                        builder: (context, box) =>
                            _ovejaYBotones(mascot, box, playful),
                      ),
                    ),
                    if (!DisenoDatos.instancia.value.ocultar.contains(
                      'panza',
                    )) ...[
                      Pieza(
                        id: 'inicio.panza',
                        child: _BellyCard(
                          hunger: mascot.hungerAt(
                            DateTime.now(),
                            config.hunger,
                          ),
                          rules: config.hunger,
                          espigas: state.espigas,
                          foodName: names.food,
                          busy: _feeding,
                          onFeed: _feed,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
                abajo: ListenableBuilder(
                  listenable: EventosServidor.instancia,
                  builder: (context, _) =>
                      Pieza(id: 'inicio.barra', child: _barraAbajo()),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
