import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';

/// Ver jugadores: quiénes ya tienen el juego, su ícono, nombre, nivel y si
/// andan activos. No se muestra nada más de cada uno.
class PlayersScreen extends StatefulWidget {
  const PlayersScreen({super.key});

  @override
  State<PlayersScreen> createState() => _PlayersScreenState();
}

class _Player {
  _Player(Map<String, dynamic> j)
    : name = (j['name'] as String?) ?? 'Jugador',
      character = (j['character_id'] as String?) ?? 'ovejita',
      color = j['avatar_color'] as String?,
      level = (j['level'] as num?)?.toInt() ?? 1,
      stops = (j['stops_done'] as num?)?.toInt() ?? 0,
      lastActive = DateTime.tryParse('${j['last_active']}'),
      me = j['is_me'] == true;

  final String name, character;
  final String? color;
  final int level, stops;
  final DateTime? lastActive;
  final bool me;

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

class _PlayersScreenState extends State<PlayersScreen> {
  Future<List<_Player>>? _players;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _players ??= _load();
  }

  Future<List<_Player>> _load() async {
    final rows = await AppScope.of(context).client
        .rpc<List<dynamic>>('list_players');
    return [for (final r in rows) _Player(Map<String, dynamic>.from(r as Map))];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              const GameTopBar(title: 'Jugadores'),
              Expanded(
                child: FutureBuilder<List<_Player>>(
                  future: _players,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return _message(
                        'No se pudo cargar la lista. Revisa tu conexión.',
                      );
                    }
                    final list = snap.data ?? const <_Player>[];
                    if (list.isEmpty) {
                      return _message('Todavía no hay jugadores.');
                    }
                    final today = list.where((p) => p.activity == 0).length;
                    return RefreshIndicator(
                      onRefresh: () async {
                        final f = _load();
                        setState(() => _players = f);
                        await f;
                      },
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                        itemCount: list.length + 1,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, i) => i == 0
                            ? _header(list.length, today)
                            : _row(list[i - 1]),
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

  Widget _header(int total, int today) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: _box(),
    child: Row(
      children: [
        const Icon(Icons.groups_rounded, color: Color(0xFF6D4C41), size: 30),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            '$total ${total == 1 ? 'jugador' : 'jugadores'} · '
            '$today ${today == 1 ? 'activo' : 'activos'} hoy',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: Color(0xFF3E2723),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _row(_Player p) {
    const labels = ['Activo hoy', 'Esta semana', 'Hace tiempo'];
    const colors = [Color(0xFF43A047), Color(0xFFF9A825), Color(0xFF9E9E9E)];
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
      decoration: _box(highlight: p.me),
      child: Row(
        children: [
          PlayerAvatar(characterId: p.character, colorId: p.color, size: 50),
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
                const SizedBox(height: 2),
                Text(
                  'Nivel ${p.level} · ${p.stops} paradas en la aventura',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF6D4C41),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: colors[p.activity].withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors[p.activity], width: 1.5),
            ),
            child: Text(
              labels[p.activity],
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: colors[p.activity],
              ),
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration _box({bool highlight = false}) => BoxDecoration(
    color: highlight ? const Color(0xFFFFF4CC) : const Color(0xF2FFFFFF),
    borderRadius: BorderRadius.circular(16),
    border: Border.all(
      color: highlight ? const Color(0xFFF9A825) : const Color(0xFF5D4037),
      width: highlight ? 3 : 2,
    ),
  );
}
