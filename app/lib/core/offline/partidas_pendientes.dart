import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

/// Una partida jugada sin conexión (o que se cortó al terminar). Se guarda
/// en el teléfono y se manda al servidor cuando vuelve internet; el servidor
/// decide los premios.
class PartidaPendiente {
  PartidaPendiente({
    required this.id,
    required this.kind,
    required this.startedAt,
    required this.finishedAt,
    this.data = const {},
  });

  /// Id único de esta partida (si se reenvía, el servidor no premia dos veces).
  final String id;

  /// 'parada', 'minijuego' o 'biblia'.
  final String kind;
  final DateTime startedAt;
  final DateTime finishedAt;

  /// Datos de la partida: parada y estrellas, juego y nivel, lo juntado...
  final Map<String, dynamic> data;

  /// Lo que se manda al servidor (sync_offline).
  Map<String, dynamic> toJson() => {
    ...data,
    'id': id,
    'kind': kind,
    'started_at': startedAt.toUtc().toIso8601String(),
    'finished_at': finishedAt.toUtc().toIso8601String(),
  };

  factory PartidaPendiente.fromJson(Map<String, dynamic> j) => PartidaPendiente(
    id: j['id'] as String,
    kind: j['kind'] as String,
    startedAt: DateTime.parse(j['started_at'] as String),
    finishedAt: DateTime.parse(j['finished_at'] as String),
    data: {
      for (final e in j.entries)
        if (!const {'id', 'kind', 'started_at', 'finished_at'}.contains(e.key))
          e.key: e.value,
    },
  );

  static final _rnd = math.Random.secure();

  /// Id nuevo, distinto en cada partida y cada teléfono.
  static String newId() {
    final t = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final r = List.generate(8, (_) => _rnd.nextInt(36).toRadixString(36));
    return 'p$t${r.join()}';
  }
}

/// Partidas pendientes de enviar, guardadas por cuenta.
class PartidasPendientes {
  PartidasPendientes._();

  static String _key(String userId) => 'partidas_pendientes_v1:$userId';

  static Future<List<PartidaPendiente>> load(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(userId));
    if (raw == null) return [];
    return [
      for (final j in jsonDecode(raw) as List)
        PartidaPendiente.fromJson(Map<String, dynamic>.from(j as Map)),
    ];
  }

  static Future<void> _save(String userId, List<PartidaPendiente> list) async {
    final prefs = await SharedPreferences.getInstance();
    if (list.isEmpty) {
      await prefs.remove(_key(userId));
    } else {
      await prefs.setString(
        _key(userId),
        jsonEncode([for (final p in list) p.toJson()]),
      );
    }
  }

  /// Los cambios van de a uno: dos al mismo tiempo no se pisan.
  static Future<void> _fila = Future.value();

  static Future<void> _cambiar(
    String userId,
    void Function(List<PartidaPendiente>) cambio,
  ) {
    final paso = _fila.then((_) async {
      final list = await load(userId);
      cambio(list);
      await _save(userId, list);
    });
    // Quien llama recibe el error; la fila sigue para los próximos.
    _fila = paso.then((_) {}, onError: (Object _) {});
    return paso;
  }

  static Future<void> add(String userId, PartidaPendiente p) =>
      _cambiar(userId, (list) => list.add(p));

  /// La guarda o, si ya hay una con ese id, la reemplaza (una partida de
  /// preguntas que sigue sumando respuestas).
  static Future<void> poner(String userId, PartidaPendiente p) =>
      _cambiar(userId, (list) {
        final i = list.indexWhere((x) => x.id == p.id);
        if (i < 0) {
          list.add(p);
        } else {
          list[i] = p;
        }
      });

  /// Borra las de esta cuenta del teléfono (al cerrar sesión o borrar la
  /// cuenta).
  static Future<void> borrar(String userId) {
    final paso = _fila.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key(userId));
    });
    _fila = paso.then((_) {}, onError: (Object _) {});
    return paso;
  }

  /// Quita las que el servidor ya recibió.
  static Future<void> remove(String userId, Set<String> ids) =>
      _cambiar(userId, (list) => list.removeWhere((p) => ids.contains(p.id)));
}
