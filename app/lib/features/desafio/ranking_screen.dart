import '../../core/guias/ayuda_al_entrar.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/offline/copia_local.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import '../../core/ui/scene_text.dart';
import 'desafio_repository.dart';
import 'desafios_screen.dart';
import 'insignia.dart';
import 'liga.dart';
import 'perla.dart';
import 'perfil_jugador_screen.dart';
import '../rebano/rebano_datos.dart';
import '../rebano/rebano_ficha_screen.dart';
import '../rebano/rebano_screen.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../../core/interfaz/boton_servidor.dart';

/// Ranking de mi liga, en tres pestañas: toda la liga, solo mis amigos y los
/// rebaños. Solo aparecen quienes ya ganaron perlas en desafíos.
class RankingScreen extends StatefulWidget {
  const RankingScreen({super.key, this.soloRebanos = false});

  /// Solo el ranking de rebaños (desde Rebaño; la liga personal está en
  /// «Mi liga»).
  final bool soloRebanos;

  @override
  State<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends State<RankingScreen> {
  /// 0 = Mi liga, 1 = Amigos, 2 = Rebaños.
  late int _tab = widget.soloRebanos ? 2 : 0;
  final _datos = <int, Future<(Ranking, bool)?>>{};
  Future<(RankingRebanos, bool)?>? _rebanos;

  Future<(RankingRebanos, bool)?> _cargarRebanos() {
    final app = AppScope.of(context);
    return CopiaLocal.traer(
      app,
      'ranking_rebanos',
      () => app.client.rpc<Object?>('rebano_ranking'),
    ).then((c) => c == null ? null : (RankingRebanos(c.datos), c.guardada));
  }

  Future<(Ranking, bool)?> _cargar(int tab) {
    final app = AppScope.of(context);
    final repo = DesafioRepository(app.client);
    return CopiaLocal.traer(
      app,
      tab == 0 ? 'ranking_liga' : 'ranking_amigos',
      () => repo.rankingCrudo(amigos: tab == 1),
    ).then((c) => c == null ? null : (Ranking(c.datos), c.guardada));
  }

  Future<void> _recargar() async {
    if (_tab == 2) {
      final f = _cargarRebanos();
      setState(() => _rebanos = f);
      await f;
      return;
    }
    final f = _cargar(_tab);
    setState(() => _datos[_tab] = f);
    await f;
  }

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
    final grupo = GrupoLiga.de(AppScope.of(context).ageGroup);
    final datos = _tab == 2 ? null : (_datos[_tab] ??= _cargar(_tab));
    if (_tab == 2) _rebanos ??= _cargarRebanos();
    return AyudaAlEntrar(
      clave: 'ranking',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: widget.soloRebanos
                      ? Interfaz.t(
                          'desafio.ranking_screen.ranking_rebanos',
                          'Ranking de rebaños',
                        )
                      : Interfaz.t('desafio.ranking_screen.ranking', 'Ranking'),
                ),
                if (!widget.soloRebanos)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                    child: CabeceraLiga(grupo: grupo),
                  ),
                if (!widget.soloRebanos)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: _pestana(
                            0,
                            Interfaz.t(
                              'desafio.ranking_screen.mi_liga',
                              'Mi liga',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _pestana(
                            1,
                            Interfaz.t(
                              'desafio.ranking_screen.amigos',
                              'Amigos',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _pestana(
                            2,
                            Interfaz.t(
                              'desafio.ranking_screen.rebanos',
                              'Rebaños',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: _tab == 2
                      ? _listaRebanos()
                      : FutureBuilder<(Ranking, bool)?>(
                          future: datos,
                          builder: (context, snap) {
                            if (snap.connectionState != ConnectionState.done) {
                              return const Center(
                                child: CircularProgressIndicator(),
                              );
                            }
                            final r = snap.data;
                            if (snap.hasError || r == null) {
                              return SinCopiaAviso(
                                texto: Interfaz.t(
                                  'desafio.ranking_screen.el_ranking_se_descarga_la_pr',
                                  'El ranking se descarga la primera vez que entras con conexión.',
                                ),
                              );
                            }
                            final (ranking, guardada) = r;
                            return RefreshIndicator(
                              onRefresh: _recargar,
                              child: ListView(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  0,
                                  14,
                                  24,
                                ),
                                children: [
                                  if (guardada)
                                    Padding(
                                      padding: EdgeInsets.only(bottom: 8),
                                      child: CopiaGuardadaAviso(
                                        texto: Interfaz.t(
                                          'desafio.ranking_screen.sin_conexion_ves_el_ultimo_r',
                                          'Sin conexión: ves el último ranking guardado.',
                                        ),
                                      ),
                                    ),
                                  if (ranking.miPuesto == null)
                                    Padding(
                                      padding: EdgeInsets.only(bottom: 10),
                                      child: SceneText(
                                        Interfaz.t(
                                          'desafio.ranking_screen.gana_tu_primer_desafio_para_entrar',
                                          'Gana tu primer desafío para entrar al ranking.',
                                        ),
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  if (ranking.lista.isEmpty)
                                    SceneText(
                                      _tab == 0
                                          ? Interfaz.t(
                                              'desafio.ranking_screen.todavia_nadie_gano_desafios_en_tu',
                                              'Todavía nadie ganó desafíos en tu liga.',
                                            )
                                          : Interfaz.t(
                                              'desafio.ranking_screen.tus_amigos_todavia_no_ganaron_desafios',
                                              'Tus amigos todavía no ganaron desafíos.',
                                            ),
                                      fontSize: 16,
                                    ),
                                  for (final f in ranking.lista)
                                    _Fila(
                                      fila: f,
                                      onPerfil: () => _perfil(ranking.lista, f),
                                    ),
                                ],
                              ),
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

  /// Ranking de rebaños de mi liga.
  Widget _listaRebanos() => FutureBuilder<(RankingRebanos, bool)?>(
    future: _rebanos,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      final r = snap.data;
      if (snap.hasError || r == null) {
        return SinCopiaAviso(
          texto: Interfaz.t(
            'desafio.ranking_screen.el_ranking_de_rebanos_se_des',
            'El ranking de rebaños se descarga la primera vez que entras con conexión.',
          ),
        );
      }
      final (ranking, guardada) = r;
      final e = EstiloDesafio.de(context);
      return RefreshIndicator(
        onRefresh: _recargar,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
          children: [
            if (guardada)
              Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: CopiaGuardadaAviso(
                  texto: Interfaz.t(
                    'desafio.ranking_screen.sin_conexion_ves_el_ultimo_r_2',
                    'Sin conexión: ves el último ranking guardado.',
                  ),
                ),
              ),
            if (ranking.miPuesto == null)
              Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: SceneText(
                  Interfaz.t(
                    'desafio.ranking_screen.crea_o_unete_a_un_rebano',
                    'Crea o únete a un rebaño desde «Mi rebaño» para sumar perlas juntos.',
                  ),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (ranking.lista.isEmpty)
              SceneText(
                Interfaz.t(
                  'desafio.ranking_screen.todavia_no_hay_rebanos_en_tu',
                  'Todavía no hay rebaños en tu liga.',
                ),
                fontSize: 16,
              ),
            for (final f in ranking.lista)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: BotonServidor(
                  id: 'desafio.ranking_screen.toque_miembro',
                  child: GestureDetector(
                    onTap: () => abrirRebano(context, f.id),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
                      decoration: e.tarjeta(destacar: f.esMio),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 38,
                            child: SceneText('${f.puesto}', fontSize: 20),
                          ),
                          const SizedBox(width: 6),
                          EmblemaRebano(
                            rango: ranking.rangos.de(f.rango),
                            size: 44,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  f.esMio
                                      ? Interfaz.f(
                                          'desafio.ranking_screen.tu_rebano',
                                          '{1} (tu rebaño)',
                                          [f.nombre],
                                        )
                                      : f.nombre,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: e.nombre,
                                ),
                                Text(
                                  '${ranking.rangos.de(f.rango)?.nombre ?? ''} · '
                                  '${f.miembros} '
                                  '${f.miembros == 1 ? 'miembro' : 'miembros'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: e.suave,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          PerlaCuenta(f.perlas, size: 22, color: e.texto),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  /// Pestaña como las de Amigos y del álbum.
  Widget _pestana(int index, String nombre) {
    final e = EstiloDesafio.de(context);
    final elegida = _tab == index;
    final acento = e.ninos
        ? (index == 0 ? PlayfulColors.blue : PlayfulColors.yellow)
        : AppColors.gold;
    final letra = elegida
        ? (e.ninos ? PlayfulColors.outline : Colors.white)
        : e.texto;
    return Material(
      color: elegida
          ? acento
          : (e.ninos ? const Color(0xFFFFFBF0) : Colors.white),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: e.ninos
              ? PlayfulColors.outline
              : (elegida ? AppColors.gold : AppColors.goldSoft),
          width: e.ninos ? 2.5 : 1.5,
        ),
      ),
      child: BotonServidor(
        id: 'desafio.ranking_screen.toque_toque',
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _tab = index),
          child: SizedBox(
            height: 46,
            child: Center(
              child: Text(
                nombre,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: letra,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.fila, required this.onPerfil});

  final FilaRanking fila;
  final VoidCallback onPerfil;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final liga = Liga.dePerlas(fila.perlas);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
        decoration: e.tarjeta(destacar: fila.esYo),
        child: Row(
          children: [
            SizedBox(
              width: 38,
              child: SceneText('${fila.puesto}', fontSize: 20),
            ),
            const SizedBox(width: 6),
            BotonServidor(
              id: 'desafio.ranking_screen.toque_toque_2',
              child: GestureDetector(
                onTap: onPerfil,
                child: PlayerAvatar(
                  characterId: fila.personaje,
                  colorId: fila.color,
                  size: 44,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fila.esYo
                        ? Interfaz.f('desafio.ranking_screen.tu', '{1} (tú)', [
                            fila.nombre,
                          ])
                        : fila.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: e.nombre,
                  ),
                  Text(
                    liga.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: e.suave,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Insignia(liga, size: 34),
            const SizedBox(width: 6),
            PerlaCuenta(fila.perlas, size: 22, color: e.texto),
          ],
        ),
      ),
    );
  }
}
