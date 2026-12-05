// Jugadores: estilo, jugador y datos de la lista.
part of '../players_screen.dart';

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
      name =
          (j['name'] as String?) ??
          Interfaz.t('players.modelos.jugador', 'Jugador'),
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
  const _Data(
    this.players, {
    this.guardada = false,
    this.desafios = const {},
    this.esperas = const {},
  });
  final List<_Player> players;

  /// A quién no le puedo volver a pedir amistad todavía (me rechazó): hasta
  /// cuándo.
  final Map<String, DateTime> esperas;

  /// Con quién hay un desafío abierto o recién jugado: ahí el botón
  /// Desafiar queda apagado.
  final Map<String, EstadoDesafio> desafios;

  /// Es la copia guardada en el teléfono (sin conexión).
  final bool guardada;
}
