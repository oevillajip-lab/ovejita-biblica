import '../../core/interfaz/interfaz.dart';

/// Un puesto del ranking de la liga.
class FilaRanking {
  FilaRanking(Map<String, dynamic> j)
    : puesto = (j['puesto'] as num?)?.toInt() ?? 0,
      pid = j['pid'] as String?,
      nombre =
          (j['nombre'] as String?) ??
          Interfaz.t('desafio.ranking_datos.jugador', 'Jugador'),
      personaje = (j['personaje'] as String?) ?? 'ovejita',
      color = j['color'] as String?,
      perlas = (j['perlas'] as num?)?.toInt() ?? 0,
      esYo = j['es_yo'] == true;

  final int puesto;
  final String? pid;
  final String nombre;
  final String personaje;
  final String? color;
  final int perlas;
  final bool esYo;
}

/// Ranking de mi liga o de mis amigos, con mi puesto (null si todavía no
/// gané ninguna perla).
class Ranking {
  Ranking(Object? data)
    : lista = [
        for (final r
            in ((data is Map ? data['lista'] : null) as List? ?? const []))
          FilaRanking(Map<String, dynamic>.from(r as Map)),
      ],
      miPuesto = data is Map && data['yo'] is Map
          ? ((data['yo'] as Map)['puesto'] as num?)?.toInt()
          : null;

  final List<FilaRanking> lista;
  final int? miPuesto;
}
