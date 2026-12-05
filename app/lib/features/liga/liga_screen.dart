import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../../core/offline/copia_local.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/diseno.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import '../desafio/desafio_repository.dart';
import '../desafio/desafios_screen.dart';
import '../desafio/elegir_amigo_screen.dart';
import '../desafio/insignia.dart';
import '../desafio/liga.dart';
import '../desafio/perfil_jugador_screen.dart';
import 'escalera_liga.dart';
import 'historial_desafios_screen.dart';
import '../desafio/te_toca.dart';
import '../desafio/desafios_panel.dart';

/// «Mi liga»: un lugar aparte, como un torneo. Arriba el grupo (Liga de
/// Valientes / de Corderitos), debajo mi rango con lo que falta, la
/// escalera completa y el ranking de los jugadores, por rango.
class LigaScreen extends StatefulWidget {
  const LigaScreen({super.key, this.abrir});

  /// Desafío a abrir al entrar (desde su notificación).
  final int? abrir;

  @override
  State<LigaScreen> createState() => _LigaScreenState();
}

class _LigaScreenState extends State<LigaScreen> {
  final _panel = GlobalKey<DesafiosPanelState>();

  /// Desafíos en los que me toca jugar: van arriba.
  List<Desafio> _pendientes = const [];

  int? _perlas;
  Future<(Ranking, bool)?>? _ranking;

  /// null = todos; si no, el índice del rango (Pastorcito = 0…).
  int? _filtro;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ranking == null) {
      unawaited(_cargarPerlas());
      _ranking = _cargarRanking();
    }
  }

  Future<void> _cargarPerlas() async {
    final copia = await CopiaLocal.traer(
      AppScope.of(context),
      'mis_perlas',
      () => misPerlas(context),
    );
    if (mounted && copia != null) {
      setState(() => _perlas = (copia.datos as num?)?.toInt() ?? 0);
    }
  }

  Future<(Ranking, bool)?> _cargarRanking() {
    final app = AppScope.of(context);
    return CopiaLocal.traer(
      app,
      'ranking_liga',
      () => DesafioRepository(app.client).rankingCrudo(amigos: false),
    ).then((c) => c == null ? null : (Ranking(c.datos), c.guardada));
  }

  /// Desafiar a un amigo: elegir juego y amigo.
  Future<void> _amigo() async {
    final juego = await elegirJuego(context);
    if (juego == null || !mounted) return;
    await Navigator.of(
      context,
    ).push(RutaServidor<void>(builder: (_) => ElegirAmigoScreen(juego: juego)));
    if (mounted) await _recargar();
  }

  /// Rival al azar (de un rango parecido, lo decide el servidor).
  Future<void> _azar() async {
    final juego = await elegirJuego(
      context,
      titulo: Interfaz.t(
        'liga.liga_screen.a_que_juego',
        '¿A qué juego quieres desafiar?',
      ),
    );
    if (juego == null || !mounted) return;
    await desafiarAzar(context, juego);
    if (mounted) await _recargar();
  }

  Future<void> _recargar() async {
    unawaited(_panel.currentState?.recargar());
    await _cargarPerlas();
    final f = _cargarRanking();
    setState(() => _ranking = f);
    await f;
  }

  void _queEsElGrupo(GrupoLiga grupo) => unawaited(
    showGameDialog(
      context,
      title: grupo.nombre,
      message: Interfaz.t(
        'liga.liga_screen.que_es_el_grupo',
        'Es tu grupo: compites con jugadores de tu misma edad. Ganando desafíos juntas perlas y subes de rango; en el ranking ves quién va primero.',
      ),
    ),
  );

  void _perfil(List<FilaRanking> lista, FilaRanking f) {
    final ids = [for (final x in lista) ?x.pid];
    final i = ids.indexOf(f.pid ?? '');
    if (i < 0) return;
    unawaited(
      Navigator.of(context).push(
        RutaServidor<void>(
          builder: (_) => PerfilJugadorScreen(jugadores: ids, inicial: i),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final grupo = GrupoLiga.de(AppScope.of(context).ageGroup);
    final perlas = _perlas;
    final mia = perlas == null ? null : Liga.dePerlas(perlas);
    return AyudaAlEntrar(
      clave: 'liga',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t('liga.liga_screen.titulo', 'Mi liga'),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _recargar,
                    child: FutureBuilder<(Ranking, bool)?>(
                      future: _ranking,
                      builder: (context, snap) {
                        final ranking = snap.data?.$1;
                        final lista = [
                          for (final f
                              in ranking?.lista ?? const <FilaRanking>[])
                            if (_filtro == null ||
                                Liga.dePerlas(f.perlas).ligaIndex == _filtro)
                              f,
                        ];
                        return ListView(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                          children: seccionesServidor(
                            'LigaScreen',
                            [
                              (
                                'grupo',
                                [
                                  BotonServidor(
                                    id: 'liga.liga_screen.toque_grupo',
                                    child: GestureDetector(
                                      onTap: () => _queEsElGrupo(grupo),
                                      child: CabeceraLiga(grupo: grupo),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                              ),
                              (
                                'mi_rango',
                                [
                                  if (mia != null)
                                    BotonServidor(
                                      id: 'liga.liga_screen.toque_mi_rango',
                                      child: GestureDetector(
                                        onTap: () => mostrarEscaleraLiga(
                                          context,
                                          perlas: perlas,
                                        ),
                                        child: _MiRango(liga: mia, e: e),
                                      ),
                                    ),
                                  const SizedBox(height: 12),
                                ],
                              ),
                              (
                                'te_toca',
                                [
                                  for (final d in _pendientes.take(3))
                                    TeToca(
                                      desafio: d,
                                      onJugar: () => unawaited(
                                        _panel.currentState?.jugar(d),
                                      ),
                                    ),
                                ],
                              ),
                              (
                                'desafiar_amigo',
                                [
                                  AppButton(
                                    id: 'liga.liga_screen.desafiar_amigo',
                                    label: Interfaz.t(
                                      'liga.liga_screen.desafiar_amigo_texto',
                                      'Desafiar a un amigo',
                                    ),
                                    icon: const Icon(
                                      Icons.person_add_alt_1_rounded,
                                    ),
                                    color: PlayfulColors.blue,
                                    onPressed: _amigo,
                                  ),
                                  const SizedBox(height: 12),
                                ],
                              ),
                              (
                                'azar',
                                [
                                  AppButton(
                                    id: 'liga.liga_screen.azar',
                                    label: Interfaz.t(
                                      'liga.liga_screen.azar_texto',
                                      'Rival al azar',
                                    ),
                                    icon: const Icon(Icons.shuffle_rounded),
                                    color: PlayfulColors.purple,
                                    onPressed: _azar,
                                  ),
                                  const SizedBox(height: 12),
                                ],
                              ),
                              (
                                'mis_desafios',
                                [
                                  DesafiosPanel(
                                    key: _panel,
                                    abrir: widget.abrir,
                                    onPendientes: (l) {
                                      if (mounted) {
                                        setState(() => _pendientes = l);
                                      }
                                    },
                                  ),
                                  const SizedBox(height: 8),
                                ],
                              ),
                              (
                                'historial',
                                [
                                  AppButton(
                                    id: 'liga.liga_screen.historial',
                                    label: Interfaz.t(
                                      'liga.liga_screen.historial_texto',
                                      'Ver todos mis desafíos',
                                    ),
                                    color: PlayfulColors.green,
                                    compact: true,
                                    onPressed: () => unawaited(
                                      Navigator.of(context).push(
                                        RutaServidor<void>(
                                          builder: (_) =>
                                              const HistorialDesafiosScreen(),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                ],
                              ),
                              (
                                'como_subir',
                                [
                                  AppButton(
                                    id: 'liga.liga_screen.como_subir',
                                    label: Interfaz.t(
                                      'liga.liga_screen.como_subir_texto',
                                      'Cómo subir de rango',
                                    ),
                                    color: PlayfulColors.blue,
                                    onPressed: () => mostrarEscaleraLiga(
                                      context,
                                      perlas: perlas,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                ],
                              ),
                              (
                                'ranking',
                                [
                                  TextoUnaLinea(
                                    Interfaz.t(
                                      'liga.liga_screen.ranking',
                                      'Ranking de la liga',
                                    ),
                                    estilo: e.nombre.copyWith(fontSize: 20),
                                  ),
                                  const SizedBox(height: 8),
                                  _Filtros(
                                    elegido: _filtro,
                                    onCambio: (f) =>
                                        setState(() => _filtro = f),
                                  ),
                                  const SizedBox(height: 10),
                                  if (ranking == null)
                                    const Padding(
                                      padding: EdgeInsets.all(24),
                                      child: Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                    )
                                  else if (lista.isEmpty)
                                    Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Text(
                                        Interfaz.t(
                                          'liga.liga_screen.nadie_en_este_rango',
                                          'Todavía nadie llegó a este rango.',
                                        ),
                                        textAlign: TextAlign.center,
                                        style: e.suave,
                                      ),
                                    )
                                  else
                                    for (final f in lista)
                                      _FilaJugador(
                                        f: f,
                                        e: e,
                                        onTap: () => _perfil(lista, f),
                                      ),
                                ],
                              ),
                            ],
                            botones: const {'desafiar_amigo', 'azar'},
                            columnasFabrica: 1,
                          ),
                        );
                      },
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
}

/// Mi rango: la tarjeta de siempre (escudo, rango, perlas, barra y lo que
/// falta) y debajo la pista para ver todos los rangos.
class _MiRango extends StatelessWidget {
  const _MiRango({required this.liga, required this.e});

  final Liga liga;
  final EstiloDesafio e;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      BarraLiga(perlas: liga.perlas),
      const SizedBox(height: 4),
      TextoUnaLinea(
        Interfaz.t(
          'liga.liga_screen.toca_el_escudo',
          'Toca el escudo para ver todos los rangos',
        ),
        estilo: e.suave.copyWith(fontSize: 12),
      ),
    ],
  );
}

/// Pestañas: todos o un rango (Pastorcito, Peregrino… Diamante).
class _Filtros extends StatelessWidget {
  const _Filtros({required this.elegido, required this.onCambio});

  final int? elegido;
  final ValueChanged<int?> onCambio;

  @override
  Widget build(BuildContext context) {
    final opciones = <(int?, String)>[
      (null, Interfaz.t('liga.liga_screen.todos', 'Todos')),
      for (final (i, l) in Liga.ligas.indexed) (i, l),
    ];
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final (valor, texto) in opciones)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(texto),
                selected: elegido == valor,
                onSelected: (_) => onCambio(valor),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilaJugador extends StatelessWidget {
  const _FilaJugador({required this.f, required this.e, required this.onTap});

  final FilaRanking f;
  final EstiloDesafio e;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => BotonServidor(
    id: 'liga.liga_screen.toque_jugador',
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: e.tarjeta(destacar: f.esYo),
        child: Row(
          children: [
            SizedBox(
              width: 34,
              child: TextoUnaLinea('${f.puesto}', estilo: e.nombre),
            ),
            PlayerAvatar(characterId: f.personaje, colorId: f.color, size: 40),
            const SizedBox(width: 10),
            Expanded(child: TextoUnaLinea(f.nombre, estilo: e.nombre)),
            Insignia(Liga.dePerlas(f.perlas), size: 34),
            const SizedBox(width: 8),
            TextoUnaLinea('${f.perlas}', estilo: e.nombre),
          ],
        ),
      ),
    ),
  );
}
