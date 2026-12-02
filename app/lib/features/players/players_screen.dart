import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/offline/copia_local.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import '../../core/ui/scene_text.dart';
import '../../core/push/push_service.dart';
import '../desafio/desafio_repository.dart';
import '../desafio/desafios_panel.dart';
import '../desafio/elegir_amigo_screen.dart';
import '../desafio/insignia.dart';
import '../desafio/liga.dart';
import '../desafio/perfil_jugador_screen.dart';
import '../desafio/perla.dart';
import '../rebano/mensajes.dart';

/// Amigos y jugadores, en dos pestañas como las del álbum: «Amigos»
/// (solicitudes, desafíos y mis amigos) y «Jugadores» (quiénes más tienen el
/// juego, para pedir amistad, con buscador por código o nombre). Cada
/// jugador muestra si está en línea. A un amigo se lo desafía en Trivia o en
/// ¡A girar!.
class PlayersScreen extends StatefulWidget {
  const PlayersScreen({super.key});

  @override
  State<PlayersScreen> createState() => _PlayersScreenState();
}

/// Colores de esta pantalla según el diseño activo, tomados del álbum y de
/// misiones: niños (colores vivos con contorno oscuro) o normal (blanco con
/// dorado fino). Solo usa la paleta del juego.
class _Estilo {
  const _Estilo(this.ninos);

  final bool ninos;

  /// Color de cada pestaña elegida: el de niños o el dorado.
  Color acento(int pestana) => ninos
      ? (pestana == 0 ? PlayfulColors.blue : PlayfulColors.yellow)
      : AppColors.gold;

  /// Letra sobre el acento: oscura en niños, blanca sobre el dorado.
  Color get sobreAcento => ninos ? PlayfulColors.outline : Colors.white;

  /// Pestaña sin elegir.
  Color get hoja => ninos ? const Color(0xFFFFFBF0) : Colors.white;

  Color get texto => ninos ? PlayfulColors.outline : AppColors.textPrimary;

  /// Tarjeta destacada (la tuya).
  Color get destacada => ninos
      ? Color.lerp(PlayfulColors.yellow, Colors.white, 0.78)!
      : AppColors.surface;

  Color get borde => ninos ? PlayfulColors.outline : AppColors.goldSoft;
  Color get bordeDestacada => ninos ? PlayfulColors.outline : AppColors.gold;
  double get anchoBorde => ninos ? 3 : 1;
  double get anchoDestacada => ninos ? 3 : 1.5;

  /// Led de «en línea».
  Color get ledEncendido => ninos ? PlayfulColors.green : AppColors.success;
  Color get ledApagado => ninos ? Colors.white : AppColors.apagado;
  Color get bordeLed => ninos ? PlayfulColors.outline : AppColors.goldSoft;
}

class _Player {
  /// [guardada]: viene de la copia del teléfono, así que no se sabe quién
  /// está en línea ahora.
  _Player(Map<String, dynamic> j, {bool guardada = false})
    : pid = j['pid'] as String?,
      name = (j['name'] as String?) ?? 'Jugador',
      character = (j['character_id'] as String?) ?? 'ovejita',
      color = j['avatar_color'] as String?,
      level = (j['level'] as num?)?.toInt() ?? 1,
      stops = (j['stops_done'] as num?)?.toInt() ?? 0,
      perlas = (j['perlas'] as num?)?.toInt() ?? 0,
      lastActive = DateTime.tryParse('${j['last_active']}'),
      online = !guardada && j['online'] == true,
      friend = (j['friend'] as String?) ?? (j['is_me'] == true ? 'me' : 'none');

  final String? pid;
  final String name, character;
  final String? color;
  final int level, stops;

  /// Perlas de su liga (para mostrar su división).
  final int perlas;
  final DateTime? lastActive;

  /// Tiene el juego abierto ahora (lo dice el servidor).
  final bool online;
  String friend; // me, none, sent, received, friends

  bool get me => friend == 'me';

  /// 0 = hoy, 1 = esta semana, 2 = hace tiempo.
  int get activity {
    final t = lastActive;
    if (t == null) return 2;
    final d = DateTime.now().difference(t.toLocal());
    if (d.inHours < 24) return 0;
    if (d.inDays < 7) return 1;
    return 2;
  }
}

class _Data {
  const _Data(this.players, {this.guardada = false, this.desafios = const {}});
  final List<_Player> players;

  /// Con quién hay un desafío abierto o recién jugado: ahí el botón
  /// Desafiar queda apagado.
  final Map<String, EstadoDesafio> desafios;

  /// Es la copia guardada en el teléfono (sin conexión).
  final bool guardada;
}

class _PlayersScreenState extends State<PlayersScreen> {
  /// null: sin conexión y nunca se guardó la lista.
  Future<_Data?>? _data;

  /// Desafíos abiertos o recientes con cada amigo (de la última carga).
  Map<String, EstadoDesafio> _desafiosCon = const {};
  final _busy = <String>{};

  /// Pestaña elegida: 0 = Amigos, 1 = Jugadores.
  int _tab = 0;

  /// Jugadores en el orden en que se muestran (para pasar de un perfil al
  /// siguiente).
  List<_Player> _orden = const [];

  final _desafios = GlobalKey<DesafiosPanelState>();

  /// Mensajes de amigos sin leer.
  int _sinLeer = 0;

  Future<void> _contarMensajes() async {
    final s = await SinLeer.pedir(context);
    if (mounted) setState(() => _sinLeer = s.amigos);
  }

  Future<void> _verMensajes() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const MensajesScreen(rebano: false),
      ),
    );
    if (mounted) await _contarMensajes();
  }

  /// Buscador de la pestaña Jugadores (por código o por nombre).
  final _buscar = TextEditingController();

  /// Resultado de la última búsqueda (null: se ve la lista de todos).
  List<_Player>? _encontrados;
  String _buscado = '';
  bool _buscando = false;

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  Future<void> _buscarJugador() async {
    final texto = _buscar.text.trim();
    FocusScope.of(context).unfocus();
    if (texto.length < 2) {
      _say('Escribe al menos 2 letras o el código (#OVI-...).');
      return;
    }
    setState(() => _buscando = true);
    try {
      final rows = await AppScope.of(context).client
          .rpc<List<dynamic>>('buscar_jugadores', params: {'p_texto': texto});
      if (!mounted) return;
      setState(() {
        _buscado = texto;
        _encontrados = [
          for (final r in rows) _Player(Map<String, dynamic>.from(r as Map)),
        ];
      });
    } catch (_) {
      _say('No se pudo buscar. Revisa tu conexión.');
    }
    if (mounted) setState(() => _buscando = false);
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

  /// Del servidor o, sin conexión, la última copia guardada.
  Future<_Data?> _load() async {
    final state = AppScope.of(context);
    final players = await CopiaLocal.traer(
      state,
      'jugadores',
      () => state.client.rpc<List<dynamic>>('list_players'),
    );
    if (players == null) return null;
    final playerRows = players.datos as List? ?? const [];
    var desafios = const <String, EstadoDesafio>{};
    if (!players.guardada) {
      try {
        desafios = await DesafioRepository(state.client).estados();
      } catch (_) {
        // Sin esa lista los botones quedan como siempre; el servidor igual
        // no deja repetir el desafío.
      }
    }
    return _Data(
      [
        for (final r in playerRows)
          _Player(
            Map<String, dynamic>.from(r as Map),
            guardada: players.guardada,
          ),
      ],
      guardada: players.guardada,
      desafios: desafios,
    );
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() => _data = f);
    await f;
  }

  void _say(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          text,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  Future<void> _act(_Player p, Future<void> Function() run) async {
    final id = p.pid;
    if (id == null || _busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      await run();
    } catch (_) {
      _say('No se pudo. Revisa tu conexión.');
    }
    if (mounted) setState(() => _busy.remove(id));
  }

  Future<void> _request(_Player p) => _act(p, () async {
    final r = await AppScope.of(context).client
        .rpc<dynamic>('send_friend_request', params: {'p_to': p.pid});
    final friend = (r is Map ? r['friend'] : null) as String?;
    setState(() => p.friend = friend ?? 'sent');
    // Solo se avisa si la solicitud es nueva (nunca dos avisos iguales).
    if (r is Map && r['nuevo'] == true) {
      unawaited(
        PushService.notify(
          p.friend == 'friends' ? 'friend_accepted' : 'friend_request',
          {'to': p.pid},
        ),
      );
    }
    _say(
      p.friend == 'friends'
          ? '¡Ahora son amigos!'
          : 'Solicitud enviada a ${p.name}',
    );
  });

  Future<void> _respond(_Player p, bool accept) => _act(p, () async {
    await AppScope.of(context).client.rpc<dynamic>(
      'respond_friend_request',
      params: {'p_from': p.pid, 'p_accept': accept},
    );
    setState(() => p.friend = accept ? 'friends' : 'none');
    if (accept) {
      unawaited(PushService.notify('friend_accepted', {'to': p.pid}));
    }
  });

  /// Desafío nuevo (Trivia o ¡A girar!) a un amigo.
  Future<void> _challenge(_Player p) async {
    final id = p.pid;
    if (id == null) return;
    await desafiarDesdeAmigos(context, id);
    if (mounted) {
      await _reload();
      await _desafios.currentState?.recargar();
    }
  }

  /// Abre el perfil del jugador; con las flechas se recorre toda la lista
  /// (o los resultados de la búsqueda).
  void _perfil(_Player p) {
    final encontrados = _encontrados;
    final lista = encontrados != null && encontrados.contains(p)
        ? encontrados
        : _orden;
    final ids = [for (final x in lista) ?x.pid];
    final i = ids.indexOf(p.pid ?? '');
    if (i < 0) return;
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PerfilJugadorScreen(jugadores: ids, inicial: i),
        ),
      ),
    );
  }

  _Estilo get _estilo => _Estilo(AppStyleData.of(context).isPlayful);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              const GameTopBar(title: 'Amigos y desafíos'),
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
                        'No se pudo cargar la lista. Revisa tu conexión.',
                      );
                    }
                    final data = snap.data;
                    if (data == null) {
                      return const SinCopiaAviso(
                        texto:
                            'Tus amigos y desafíos se descargan la primera vez '
                            'que entras con conexión. Vuelve cuando tengas '
                            'internet.',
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
                    final today = players.where((p) => p.activity == 0).length;
                    _orden = [...requests, ...friends, ...others];
                    _desafiosCon = data.desafios;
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
    );
  }

  /// Pestañas: dos botones con su contador, como las del álbum.
  Widget _tabs(int friends, int others) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
    child: Row(
      children: [
        Expanded(child: _tabButton(0, 'Amigos', friends)),
        const SizedBox(width: 8),
        Expanded(child: _tabButton(1, 'Jugadores', others)),
      ],
    ),
  );

  Widget _tabButton(int index, String name, int count) {
    final e = _estilo;
    final chosen = _tab == index;
    final letter = chosen ? e.sobreAcento : e.texto;
    return Material(
      color: chosen ? e.acento(index) : e.hoja,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: e.ninos
              ? PlayfulColors.outline
              : (chosen ? AppColors.gold : AppColors.goldSoft),
          width: e.ninos ? 2.5 : 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => _tab = index),
        child: SizedBox(
          height: 58,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                name,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: letter,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: letter,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _friendsTab(
    List<_Player> requests,
    List<_Player> friends,
    bool guardada,
  ) {
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
        children: [
          if (guardada) _offlineNotice(),
          // Mensajes de amigos (con el numerito de los nuevos).
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                SobreBoton(cuenta: _sinLeer, onTap: _verMensajes, size: 46),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _sinLeer > 0
                        ? '$_sinLeer ${_sinLeer == 1 ? 'mensaje nuevo' : 'mensajes nuevos'}'
                        : 'Mensajes de tus amigos',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: TextoFondo.fuerte(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (requests.isNotEmpty) ...[
            _title('Solicitudes de amistad'),
            for (final p in requests) _row(p),
          ],
          DesafiosPanel(key: _desafios),
          _title(
            friends.isEmpty ? 'Mis amigos' : 'Mis amigos (${friends.length})',
          ),
          if (friends.isEmpty)
            _hint(
              'Todavía no tienes amigos. En la pestaña «Jugadores» toca '
              '«Agregar» para enviar una solicitud, o búscalos por su código '
              'de jugador. A tus amigos puedes desafiarlos en Trivia y en '
              '¡A girar!.',
            ),
          for (final p in friends) _row(p),
        ],
      ),
    );
  }

  Widget _playersTab(List<_Player> others, int today, bool guardada) {
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
        children: [
          if (guardada) _offlineNotice(),
          if (!guardada) _buscador(),
          if (_encontrados case final encontrados?) ...[
            _title('Resultados para «$_buscado»'),
            if (encontrados.isEmpty)
              _hint(
                'No encontramos a nadie con ese código o nombre en tu grupo '
                'de edad.',
              ),
            for (final p in encontrados) _row(p),
            const SizedBox(height: 4),
            AppButton(
              label: 'Ver todos los jugadores',
              color: PlayfulColors.blue,
              compact: true,
              onPressed: _verTodos,
            ),
          ] else ...[
            _title(
              'Todos los jugadores · $today '
              '${today == 1 ? 'activo' : 'activos'} hoy',
            ),
            if (others.isEmpty)
              _hint('Por ahora no hay otros jugadores para agregar.'),
            for (final p in others) _row(p),
          ],
        ],
      ),
    );
  }

  /// Caja para buscar por código (#OVI-XXXX) o por nombre.
  Widget _buscador() {
    final e = _estilo;
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: e.borde, width: e.anchoBorde),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _buscar,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _buscarJugador(),
              style: TextStyle(color: e.texto, fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                hintText: 'Código #OVI-... o nombre',
                hintStyle: const TextStyle(color: AppColors.textSecondary),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                border: borde,
                enabledBorder: borde,
                focusedBorder: borde.copyWith(
                  borderSide: BorderSide(
                    color: e.bordeDestacada,
                    width: e.anchoDestacada,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          _buscando
              ? const SizedBox(
                  width: 120,
                  child: Center(
                    child: SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                  ),
                )
              : _action('Buscar', PlayfulColors.green, _buscarJugador),
        ],
      ),
    );
  }

  /// Sin conexión: lo que se ve es la copia guardada.
  Widget _offlineNotice() => const Padding(
    padding: EdgeInsets.only(bottom: 4),
    child: CopiaGuardadaAviso(
      texto:
          'Sin conexión: ves la última lista guardada. Para agregar amigos '
          'o desafiarlos hace falta internet.',
    ),
  );

  /// Título de sección: el texto de escena de inicio («MODOS DE JUEGO» en
  /// niños, «Modos de juego» en el normal).
  Widget _title(String text) {
    final playful = _estilo.ninos;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
      child: SizedBox(
        width: double.infinity,
        child: SceneText(
          playful ? text.toUpperCase() : text,
          fontSize: playful ? 22 : 18,
          letterSpacing: playful ? 1.5 : 0.3,
          textAlign: playful ? TextAlign.center : TextAlign.start,
        ),
      ),
    );
  }

  Widget _hint(String text) {
    final e = _estilo;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _box(e),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: e.texto,
        ),
      ),
    );
  }

  Widget _message(String text) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: SceneText(text, fontSize: 18),
    ),
  );

  Widget _row(_Player p) {
    final e = _estilo;
    final busy = p.pid != null && _busy.contains(p.pid);
    Widget? action;
    if (busy) {
      action = const SizedBox(
        width: 26,
        height: 26,
        child: CircularProgressIndicator(strokeWidth: 3),
      );
    } else {
      switch (p.friend) {
        case 'none':
          action = _action('Agregar', PlayfulColors.blue, () => _request(p));
        case 'sent':
          action = const Text(
            'Enviada',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          );
        case 'received':
          action = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _action('Aceptar', PlayfulColors.green, () => _respond(p, true)),
              const SizedBox(height: 6),
              _action('Rechazar', PlayfulColors.red, () => _respond(p, false)),
            ],
          );
        case 'friends':
          // Desafiar y, abajo, mandarle un mensaje (así el nombre no se
          // achica).
          action = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _botonDesafiar(p),
              const SizedBox(height: 6),
              _action(
                'Mensaje',
                PlayfulColors.blue,
                () => mandarFrase(context, para: p.pid, paraNombre: p.name),
              ),
            ],
          );
      }
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: _box(e, highlight: p.me),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => _perfil(p),
              child: PlayerAvatar(
                characterId: p.character,
                colorId: p.color,
                size: 48,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.me ? '${p.name} (tú)' : p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: e.texto,
                    ),
                  ),
                  Text(
                    'Nivel ${p.level} · ${p.stops} paradas',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  // Su división y sus perlas.
                  Row(
                    children: [
                      Insignia(Liga.dePerlas(p.perlas), size: 24),
                      const SizedBox(width: 6),
                      PerlaCuenta(p.perlas, size: 18, color: e.texto),
                    ],
                  ),
                  const SizedBox(height: 2),
                  _presence(p, e),
                ],
              ),
            ),
            if (action != null) ...[const SizedBox(width: 10), action],
          ],
        ),
      ),
    );
  }

  /// Led y texto pequeño: encendido con «En línea» si tiene el juego
  /// abierto; apagado con «Desconectado» si no. El texto se achica con
  /// puntos suspensivos antes que meterse debajo del botón.
  Widget _presence(_Player p, _Estilo e) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.online ? e.ledEncendido : e.ledApagado,
            border: Border.all(
              color: e.ninos
                  ? e.bordeLed
                  : (p.online ? AppColors.success : e.bordeLed),
              width: e.ninos ? 1.5 : 1,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            p.online ? 'En línea' : 'Desconectado',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: p.online ? e.texto : AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  /// Botón de las tarjetas: el botón del juego (de color con contorno en
  /// niños, blanco con borde dorado en el normal).
  Widget _action(String label, Color color, VoidCallback? onTap) => SizedBox(
    width: 120,
    child: AppButton(
      label: label,
      color: color,
      compact: true,
      onPressed: onTap,
    ),
  );

  /// Desafiar: apagado mientras hay un desafío abierto con ese amigo o si
  /// hace poco jugaron (dice cuándo se puede de nuevo).
  Widget _botonDesafiar(_Player p) {
    final estado = _desafiosCon[p.pid];
    if (estado == null) {
      return _action('Desafiar', PlayfulColors.orange, () => _challenge(p));
    }
    return _action(estado.etiqueta, PlayfulColors.orange, null);
  }

  /// Tarjeta como las de misiones.
  BoxDecoration _box(_Estilo e, {bool highlight = false}) => BoxDecoration(
    color: highlight ? e.destacada : Colors.white,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(
      color: highlight ? e.bordeDestacada : e.borde,
      width: highlight ? e.anchoDestacada : e.anchoBorde,
    ),
  );
}
