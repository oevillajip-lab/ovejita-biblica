import '../../core/app_state.dart';
import '../../core/modules/game_registry.dart';
import '../../core/offline/copia_local.dart';
import '../../core/offline/sesion_guardada.dart';
import '../desafio/desafio_repository.dart';
import '../missions/missions_repository.dart';
import '../ranking_juego/ranking_juego_screen.dart';

/// Apenas hay conexión, deja guardado en el teléfono todo lo que se puede
/// mirar (rebaño, liga, rankings de liga, amigos, rebaños y de cada juego,
/// desafíos, misiones, logros, jugadores y planes de lectura), aunque nunca
/// se haya entrado: así cada pantalla abre al instante y sin internet se ve
/// lo de la última vez. De a uno y por detrás; lo que falla queda con la
/// copia de antes.
Future<void> precargarPantallas(AppState state) async {
  final user = state.auth.currentUser;
  if (user == null || state.offline) return;
  // Antes estas copias iban junto con la sesión: se sacan de ahí.
  await SesionGuardada.quitar(user.id, (k) => k.startsWith('pantalla:'));
  final c = state.client;
  final desafios = DesafioRepository(c);
  final pantallas = <String, Future<Object?> Function()>{
    'rebano': () => c.rpc<Object?>('rebano_mio'),
    'rebano_escalera': () => c.rpc<Object?>('rebano_escalera'),
    'ranking_rebanos': () => c.rpc<Object?>('rebano_ranking'),
    'ranking_liga': () => desafios.rankingCrudo(amigos: false),
    'ranking_amigos': () => desafios.rankingCrudo(amigos: true),
    'desafios': desafios.listaCruda,
    'mis_perlas': () async {
      final r = await c.rpc<dynamic>(
        'perfil_jugador',
        params: {'p_user': user.id},
      );
      return r is Map ? (r['perlas'] as num?)?.toInt() ?? 0 : 0;
    },
    'misiones': MissionsRepository(c).todayRows,
    'logros_servidor': () => c.rpc<Object?>('logros_estado'),
    'jugadores': () => c.rpc<Object?>('list_players'),
    'planes': () => c.rpc<Object?>('planes_lista'),
    // El ranking de cada juego que ve este jugador (récord y total).
    for (final g in GameRegistry.available(
      config: state.config,
      ageGroup: state.ageGroup,
    ))
      for (final tipo in const ['record', 'total'])
        RankingJuegoScreen.claveCopia(g.id, tipo): () =>
            RankingJuegoScreen.pedir(c, g.id, tipo),
  };
  for (final e in pantallas.entries) {
    if (state.offline) return;
    await CopiaLocal.precargar(state, e.key, e.value);
  }
}
