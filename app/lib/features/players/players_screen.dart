import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/offline/copia_local.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/al_volver.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import '../../core/ui/scene_text.dart';
import '../../core/push/push_service.dart';
import '../desafio/desafio_repository.dart';
import '../desafio/elegir_amigo_screen.dart';
import '../desafio/insignia.dart';
import '../desafio/liga.dart';
import '../desafio/perfil_jugador_screen.dart';
import '../desafio/perla.dart';
import '../rebano/mensajes.dart';
import '../../core/errores/errores.dart';
import '../desafio/boton_revancha.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/servidor/mensajes_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../../core/interfaz/boton_servidor.dart';

part 'partes/acciones.dart';
part 'partes/modelos.dart';
part 'partes/vistas.dart';

/// Amigos y jugadores, en dos pestañas como las del álbum: «Amigos»
/// (solicitudes, desafíos y mis amigos) y «Jugadores» (quiénes más tienen el
/// juego, para pedir amistad, con buscador por código o nombre). Cada
/// jugador muestra si está en línea. A un amigo se lo desafía en Trivia o en
/// ¡A girar!.
class PlayersScreen extends StatefulWidget {
  const PlayersScreen({super.key, this.solicitud});

  /// El jugador de una solicitud de amistad a la que lleva un aviso: queda
  /// resaltado, arriba de todo, listo para aceptar o rechazar.
  final String? solicitud;

  @override
  State<PlayersScreen> createState() => _PlayersScreenState();
}

class _PlayersScreenState extends State<PlayersScreen>
    with AlVolver<PlayersScreen> {
  /// Para las partes que están en otros archivos
  /// (setState solo se puede llamar desde la propia clase).
  void _redibujar(VoidCallback cambio) => setState(cambio);

  /// null: sin conexión y nunca se guardó la lista.
  Future<_Data?>? _data;

  /// Desafíos abiertos o recientes con cada amigo (de la última carga).
  Map<String, EstadoDesafio> _desafiosCon = const {};

  /// A quién no le puedo volver a pedir amistad todavía (me rechazó).
  Map<String, DateTime> _esperas = const {};
  final _busy = <String>{};

  /// Pestaña elegida: 0 = Amigos, 1 = Jugadores.
  int _tab = 0;

  /// Jugadores en el orden en que se muestran (para pasar de un perfil al
  /// siguiente).
  List<_Player> _orden = const [];

  /// Mensajes de amigos sin leer (de Pendientes: cambia al instante).
  int get _sinLeer => Pendientes.instancia.sinLeer.amigos;

  Future<void> _contarMensajes() =>
      Pendientes.instancia.refrescar(AppScope.of(context));

  void _pendientesCambio() {
    if (mounted) setState(() {});
  }

  /// Al volver de un chat, un perfil o un desafío: se pone al día solo, sin
  /// vaciar la lista mientras tanto.
  @override
  void alVolver() {
    unawaited(_contarMensajes());
    unawaited(
      _load().then((d) {
        if (mounted && d != null) setState(() => _data = Future.value(d));
      }),
    );
  }

  /// Buscador de la pestaña Jugadores (por código o por nombre).
  final _buscar = TextEditingController();

  /// Resultado de la última búsqueda (null: se ve la lista de todos).
  List<_Player>? _encontrados;
  String _buscado = '';
  bool _buscando = false;

  /// Las etiquetas «En 5 h» se actualizan solas.
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    DesafioRepository.cambios.addListener(_alCambiarDesafios);
    Pendientes.instancia.addListener(_pendientesCambio);
    _reloj = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  /// Un desafío cambió (en esta u otra pantalla): los botones se ponen al día.
  void _alCambiarDesafios() {
    if (mounted) unawaited(_reload());
  }

  @override
  void dispose() {
    DesafioRepository.cambios.removeListener(_alCambiarDesafios);
    Pendientes.instancia.removeListener(_pendientesCambio);
    _reloj?.cancel();
    _buscar.dispose();
    super.dispose();
  }

  void _verTodos() {
    _buscar.clear();
    setState(() => _encontrados = null);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_data == null) {
      _data = _load();
      unawaited(_contarMensajes());
    }
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() => _data = f);
    await f;
  }

  _Estilo get _estilo => _Estilo(AppStyleData.of(context).isPlayful);

  @override
  Widget build(BuildContext context) {
    return AyudaAlEntrar(
      clave: 'jugadores',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t(
                    'players.players_screen.amigos_y_desafios',
                    'Amigos y desafíos',
                  ),
                ),
                Expanded(
                  child: FutureBuilder<_Data?>(
                    future: _data,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done &&
                          !snap.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snap.hasError) {
                        return _message(
                          Interfaz.t(
                            'players.players_screen.no_se_pudo_cargar_la_lista',
                            'No se pudo cargar la lista. Revisa tu conexión.',
                          ),
                        );
                      }
                      final data = snap.data;
                      if (data == null) {
                        return SinCopiaAviso(
                          texto: Interfaz.t(
                            'players.players_screen.tus_amigos_y_desafios_se_des',
                            'Tus amigos y desafíos se descargan la primera vez que entras con conexión. Vuelve cuando tengas internet.',
                          ),
                        );
                      }
                      final players = data.players;
                      final requests = players
                          .where((p) => p.friend == 'received')
                          .toList();
                      final friends = players
                          .where((p) => p.friend == 'friends')
                          .toList();
                      final others = players
                          .where(
                            (p) =>
                                p.friend != 'received' && p.friend != 'friends',
                          )
                          .toList();
                      final today = players
                          .where((p) => p.activity == 0)
                          .length;
                      _orden = [...requests, ...friends, ...others];
                      _desafiosCon = data.desafios;
                      _esperas = {...data.esperas, ..._esperas};
                      return Column(
                        children: [
                          _tabs(friends.length, others.length),
                          Expanded(
                            // Las dos listas quedan armadas: cada una conserva
                            // dónde estaba al cambiar de pestaña.
                            child: IndexedStack(
                              index: _tab,
                              children: [
                                _friendsTab(requests, friends, data.guardada),
                                _playersTab(others, today, data.guardada),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
