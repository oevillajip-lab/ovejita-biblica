import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import '../../core/push/push_service.dart';
import 'duel_screen.dart';

/// Amigos y jugadores: quiénes tienen el juego (ícono, nombre, nivel y si
/// andan activos), pedir amistad y desafiar a un amigo a un duelo de
/// preguntas por turnos.
class PlayersScreen extends StatefulWidget {
  const PlayersScreen({super.key});

  @override
  State<PlayersScreen> createState() => _PlayersScreenState();
}

class _Player {
  _Player(Map<String, dynamic> j)
    : pid = j['pid'] as String?,
      name = (j['name'] as String?) ?? 'Jugador',
      character = (j['character_id'] as String?) ?? 'ovejita',
      color = j['avatar_color'] as String?,
      level = (j['level'] as num?)?.toInt() ?? 1,
      stops = (j['stops_done'] as num?)?.toInt() ?? 0,
      lastActive = DateTime.tryParse('${j['last_active']}'),
      friend = (j['friend'] as String?) ?? (j['is_me'] == true ? 'me' : 'none');

  final String? pid;
  final String name, character;
  final String? color;
  final int level, stops;
  final DateTime? lastActive;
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

class _Duel {
  _Duel(Map<String, dynamic> j)
    : id = (j['id'] as num).toInt(),
      rivalName = (j['rival_name'] as String?) ?? 'Jugador',
      rivalCharacter = (j['rival_character'] as String?) ?? 'ovejita',
      rivalColor = j['rival_color'] as String?,
      myTurn = j['my_turn'] == true,
      myScore = (j['my_score'] as num?)?.toInt(),
      rivalScore = (j['rival_score'] as num?)?.toInt(),
      status = (j['status'] as String?) ?? 'playing';

  final int id;
  final String rivalName, rivalCharacter;
  final String? rivalColor;
  final bool myTurn;
  final int? myScore, rivalScore;
  final String status;
}

class _Data {
  const _Data(this.players, this.duels);
  final List<_Player> players;
  final List<_Duel> duels;
}

class _PlayersScreenState extends State<PlayersScreen> {
  Future<_Data>? _data;
  final _busy = <String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _data ??= _load();
  }

  Future<_Data> _load() async {
    final client = AppScope.of(context).client;
    final rows = await client.rpc<List<dynamic>>('list_players');
    List<dynamic> duels = const [];
    try {
      duels = await client.rpc<List<dynamic>>('list_duels');
    } catch (_) {}
    return _Data(
      [for (final r in rows) _Player(Map<String, dynamic>.from(r as Map))],
      [for (final r in duels) _Duel(Map<String, dynamic>.from(r as Map))],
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
    unawaited(
      PushService.notify(
        p.friend == 'friends' ? 'friend_accepted' : 'friend_request',
        {'to': p.pid},
      ),
    );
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

  Future<void> _challenge(_Player p) => _act(p, () async {
    final r = await AppScope.of(context).client
        .rpc<dynamic>('create_duel', params: {'p_opponent': p.pid});
    final map = r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
    if (map['ok'] != true) {
      _say(
        map['reason'] == 'open_duel'
            ? 'Ya tienen un duelo sin terminar con ${p.name}.'
            : 'No se pudo crear el duelo.',
      );
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DuelScreen(
          duelId: (map['id'] as num).toInt(),
          rivalName: p.name,
          questions: map['questions'] as List<dynamic>,
        ),
      ),
    );
    if (mounted) await _reload();
  });

  Future<void> _playDuel(_Duel d) async {
    try {
      final r = await AppScope.of(context).client
          .rpc<dynamic>('get_duel', params: {'p_duel': d.id});
      final map = r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
      if (map['ok'] != true || !mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DuelScreen(
            duelId: d.id,
            rivalName: d.rivalName,
            questions: map['questions'] as List<dynamic>,
          ),
        ),
      );
      if (mounted) await _reload();
    } catch (_) {
      _say('No se pudo abrir el duelo.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              const GameTopBar(title: 'Amigos'),
              Expanded(
                child: FutureBuilder<_Data>(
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
                    final data = snap.data ?? const _Data([], []);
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
                    return RefreshIndicator(
                      onRefresh: _reload,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                        children: [
                          if (requests.isNotEmpty) ...[
                            _title('Solicitudes de amistad'),
                            for (final p in requests) _row(p),
                          ],
                          if (data.duels.isNotEmpty) ...[
                            _title('Duelos de preguntas'),
                            for (final d in data.duels) _duelRow(d),
                          ],
                          _title(
                            friends.isEmpty
                                ? 'Mis amigos'
                                : 'Mis amigos (${friends.length})',
                          ),
                          if (friends.isEmpty)
                            _hint(
                              'Todavía no tienes amigos. Toca «Agregar» en un '
                              'jugador de la lista para enviarle una solicitud. '
                              'Con tus amigos puedes jugar duelos de preguntas.',
                            ),
                          for (final p in friends) _row(p),
                          _title(
                            'Todos los jugadores · $today '
                            '${today == 1 ? 'activo' : 'activos'} hoy',
                          ),
                          for (final p in others) _row(p),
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
    );
  }

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w900,
        color: Color(0xFF3E2723),
      ),
    ),
  );

  Widget _hint(String text) => Container(
    padding: const EdgeInsets.all(12),
    decoration: _box(),
    child: Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w700,
        color: Color(0xFF6D4C41),
      ),
    ),
  );

  Widget _message(String text) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
    ),
  );

  Widget _duelRow(_Duel d) {
    final String text;
    final Color color;
    if (d.status == 'declined') {
      text = 'Rechazado';
      color = const Color(0xFF9E9E9E);
    } else if (d.status == 'done') {
      final me = d.myScore ?? 0, rival = d.rivalScore ?? 0;
      text = me > rival
          ? '¡Ganaste! $me a $rival'
          : (me == rival ? 'Empate $me a $rival' : 'Perdiste $me a $rival');
      color = me >= rival ? const Color(0xFF43A047) : const Color(0xFFE53935);
    } else if (d.myTurn) {
      text = '¡Te toca jugar!';
      color = const Color(0xFFF57C00);
    } else {
      text = 'Esperando a ${d.rivalName} · tú: ${d.myScore ?? 0}/5';
      color = const Color(0xFF5D7FA3);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: d.myTurn ? () => _playDuel(d) : null,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
          decoration: _box(highlight: d.myTurn),
          child: Row(
            children: [
              PlayerAvatar(
                characterId: d.rivalCharacter,
                colorId: d.rivalColor,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Duelo con ${d.rivalName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF3E2723),
                      ),
                    ),
                    Text(
                      text,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
              if (d.myTurn)
                const Icon(
                  Icons.play_circle_fill_rounded,
                  color: Color(0xFFF57C00),
                  size: 34,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(_Player p) {
    const labels = ['Activo hoy', 'Esta semana', 'Hace tiempo'];
    const colors = [Color(0xFF43A047), Color(0xFFF9A825), Color(0xFF9E9E9E)];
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
          action = _small(
            'Agregar',
            const Color(0xFF4DB6EA),
            () => _request(p),
          );
        case 'sent':
          action = const Text(
            'Enviada',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: Color(0xFF9E9E9E),
            ),
          );
        case 'received':
          action = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _small(
                'Aceptar',
                const Color(0xFF43A047),
                () => _respond(p, true),
              ),
              IconButton(
                onPressed: () => _respond(p, false),
                icon: const Icon(Icons.close_rounded),
                color: const Color(0xFF9E9E9E),
              ),
            ],
          );
        case 'friends':
          action = _small(
            'Desafiar',
            const Color(0xFFF57C00),
            () => _challenge(p),
          );
      }
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: _box(highlight: p.me),
        child: Row(
          children: [
            PlayerAvatar(characterId: p.character, colorId: p.color, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.me ? '${p.name} (tú)' : p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF3E2723),
                    ),
                  ),
                  Text(
                    'Nivel ${p.level} · ${p.stops} paradas',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF6D4C41),
                    ),
                  ),
                  Text(
                    labels[p.activity],
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: colors[p.activity],
                    ),
                  ),
                ],
              ),
            ),
            ?action,
          ],
        ),
      ),
    );
  }

  Widget _small(String label, Color color, VoidCallback onTap) => Material(
    color: color,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 14,
          ),
        ),
      ),
    ),
  );

  BoxDecoration _box({bool highlight = false}) => BoxDecoration(
    color: highlight ? const Color(0xFFFFF4CC) : const Color(0xF2FFFFFF),
    borderRadius: BorderRadius.circular(16),
    border: Border.all(
      color: highlight ? const Color(0xFFF9A825) : const Color(0xFF5D4037),
      width: highlight ? 3 : 2,
    ),
  );
}
