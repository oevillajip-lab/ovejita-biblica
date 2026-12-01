import 'package:supabase_flutter/supabase_flutter.dart';

/// Una misión del día. El avance lo cuenta el servidor.
class DailyMission {
  const DailyMission({
    required this.id,
    required this.kind,
    required this.title,
    required this.goal,
    required this.progress,
    required this.claimed,
    required this.rewardSteps,
    required this.rewardEspigas,
    required this.rewardTalentos,
    this.rewardLamps = 0,
  });

  final String id;
  final String kind;
  final String title;
  final int goal;
  final int progress;
  final bool claimed;
  final int rewardSteps;
  final int rewardEspigas;
  final int rewardTalentos;
  final int rewardLamps;

  bool get done => progress >= goal;
  bool get claimable => done && !claimed;

  factory DailyMission.fromJson(Map<String, dynamic> j) => DailyMission(
    id: j['id'] as String,
    kind: j['kind'] as String,
    title: j['title'] as String,
    goal: (j['goal'] as num).toInt(),
    progress: (j['progress'] as num?)?.toInt() ?? 0,
    claimed: j['claimed'] == true,
    rewardSteps: (j['reward_steps'] as num?)?.toInt() ?? 0,
    rewardEspigas: (j['reward_espigas'] as num?)?.toInt() ?? 0,
    rewardTalentos: (j['reward_talentos'] as num?)?.toInt() ?? 0,
    rewardLamps: (j['reward_lamps'] as num?)?.toInt() ?? 0,
  );
}

/// Habla con `get_daily_missions` y `claim_mission`.
class MissionsRepository {
  MissionsRepository(this._client);

  final SupabaseClient _client;

  Future<List<DailyMission>> today() async =>
      fromRows(await _client.rpc('get_daily_missions'));

  /// La respuesta cruda de `get_daily_missions` (la del servidor o la
  /// guardada en el teléfono).
  Future<Object?> todayRows() => _client.rpc<Object?>('get_daily_missions');

  static List<DailyMission> fromRows(Object? data) => (data as List)
      .map((e) => DailyMission.fromJson(Map<String, dynamic>.from(e as Map)))
      .toList();

  /// Cobra el premio. Devuelve la respuesta del servidor (con los totales)
  /// o null si no se pudo.
  Future<Map<String, dynamic>?> claim(String id) async {
    final data = Map<String, dynamic>.from(
      await _client.rpc('claim_mission', params: {'mission_id': id}) as Map,
    );
    return data['ok'] == true ? data : null;
  }
}
