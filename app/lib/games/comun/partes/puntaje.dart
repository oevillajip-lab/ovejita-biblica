part of '../minigame_shell.dart';

extension _Puntaje on _MinigameShellState {
  /// Puntaje y récord de la partida que terminó. Con conexión manda el del
  /// servidor (lo que vale para el ranking); sin conexión, el del teléfono
  /// (el servidor lo recalcula al volver). El récord también queda en el
  /// teléfono para verlo sin conexión. Lo pinta quien llama (setState).
  Future<void> _anotarRecord(Object? puntaje, int local) async {
    final uid = AppScope.of(context).auth.currentUser?.id;
    final juego = widget.gameId;
    final p = puntaje is Map ? puntaje : null;
    final puntos = p?['ok'] == true
        ? ((p?['puntos'] as num?)?.toInt() ?? local)
        : local;
    final delServidor = (p?['record'] as num?)?.toInt();
    final antes = _record;
    var record = math.max(antes, puntos);
    if (uid != null && juego != null) {
      record = await RecordLocal.anotar(
        uid,
        juego,
        math.max(puntos, delServidor ?? 0),
      );
    }
    _puntos = puntos;
    _record = record;
    _nuevoRecord = p?['nuevo_record'] == true || (puntos > antes && puntos > 0);
  }
}

/// «Ver ranking» en la entrada del juego, con mi récord.
class _BotonRanking extends StatelessWidget {
  const _BotonRanking({
    required this.juego,
    required this.nombre,
    required this.portada,
    required this.record,
  });

  final String juego;
  final String nombre;
  final String? portada;
  final int record;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (record > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Center(
            child: GamePill(
              text: Interfaz.f(
                'comun.minigame_shell.tu_record',
                'Tu récord: {1}',
                [numeroCompleto(record)],
              ),
            ),
          ),
        ),
      AppButton(
        id: 'comun.minigame_shell.ver_ranking',
        label: Interfaz.t('comun.minigame_shell.ver_ranking', 'Ver ranking'),
        color: PlayfulColors.yellow,
        icon: const Icon(Icons.emoji_events_rounded),
        compact: true,
        onPressed: () => Navigator.of(context).push(
          RutaServidor<void>(
            builder: (_) => RankingJuegoScreen(
              juego: juego,
              nombre: nombre,
              portada: portada,
            ),
          ),
        ),
      ),
    ],
  );
}

/// Al terminar: los puntos de la partida, grandes, y el récord (con festejo
/// si es nuevo).
class _PuntajeResultado extends StatelessWidget {
  const _PuntajeResultado({
    required this.puntos,
    required this.record,
    required this.nuevo,
  });

  final int puntos;
  final int record;
  final bool nuevo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Column(
      children: [
        if (nuevo)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFFFC93C),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: PlayfulColors.outline, width: 2.5),
            ),
            child: Text(
              Interfaz.t('comun.minigame_shell.nuevo_record', '¡Nuevo récord!'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: PlayfulColors.outline,
              ),
            ),
          ),
        Text(
          numeroCompleto(puntos),
          // Va directo sobre el cielo: clara de noche, oscura de día.
          style: TextStyle(
            fontSize: 40,
            fontWeight: FontWeight.w900,
            color: TextoFondo.fuerte(context),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          Interfaz.f(
            'comun.minigame_shell.puntos_record',
            'puntos · récord {1}',
            [numeroCompleto(math.max(record, puntos))],
          ),
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: TextoFondo.suave(context),
          ),
        ),
      ],
    ),
  );
}
