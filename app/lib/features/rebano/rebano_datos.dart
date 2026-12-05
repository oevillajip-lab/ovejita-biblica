/// Datos de los rebaños tal como los manda el servidor (`rebano_mio` y
/// `rebano_ranking`). Los nombres de los rangos, los puntos para subir y sus
/// emblemas vienen del servidor: se cambian sin compilar.
library;

import '../../core/interfaz/interfaz.dart';

/// Un rango de rebaño (Redil, Aprisco...).
class RangoRebano {
  RangoRebano(Map<String, dynamic> j)
    : nombre =
          (j['nombre'] as String?) ??
          Interfaz.t('rebano.rebano_datos.rebano', 'Rebaño'),
      desde = (j['desde'] as num?)?.toInt() ?? 0,
      miembros = (j['miembros'] as num?)?.toInt() ?? 0,
      emblema = j['emblema'] as String?;

  final String nombre;

  /// Perlas del rebaño desde las que se tiene este rango.
  final int desde;

  /// Miembros activos que pide (jugaron en los últimos días).
  final int miembros;

  /// Imagen del emblema (en contenido/recursos/assets/rebanos/).
  final String? emblema;
}

/// Lista de rangos con ayudas para ubicar un rebaño.
class RangosRebano {
  RangosRebano(Object? lista)
    : todos = [
        for (final r in (lista as List? ?? const []))
          RangoRebano(Map<String, dynamic>.from(r as Map)),
      ];

  final List<RangoRebano> todos;

  /// Rango número [n] (de 1 en adelante).
  RangoRebano? de(int n) => n >= 1 && n <= todos.length ? todos[n - 1] : null;

  /// El siguiente al número [n] (null si es el último).
  RangoRebano? siguiente(int n) => de(n + 1);

  /// Avance de 0 a 1 entre el rango [n] y el siguiente.
  double progreso(int n, int perlas) {
    final actual = de(n), prox = siguiente(n);
    if (actual == null || prox == null) return 1;
    final tramo = prox.desde - actual.desde;
    if (tramo <= 0) return 1;
    return ((perlas - actual.desde) / tramo).clamp(0.0, 1.0);
  }
}

class MiembroRebano {
  MiembroRebano(Map<String, dynamic> j)
    : pid = j['pid'] as String,
      nombre =
          (j['nombre'] as String?) ??
          Interfaz.t('rebano.rebano_datos.jugador', 'Jugador'),
      personaje = (j['personaje'] as String?) ?? 'ovejita',
      color = j['color'] as String?,
      perlas = (j['perlas'] as num?)?.toInt() ?? 0,
      perlasLiga = (j['perlas_liga'] as num?)?.toInt() ?? 0,
      semillas = (j['semillas'] as num?)?.toInt() ?? 0,
      semillasMes = (j['semillas_mes'] as num?)?.toInt() ?? 0,
      esDueno = j['es_dueno'] == true,
      esYo = j['es_yo'] == true,
      online = j['online'] == true;

  final String pid;
  final String nombre;
  final String personaje;
  final String? color;

  /// Perlas que aportó al rebaño desde que entró.
  final int perlas;

  /// Todas sus perlas de la liga (para su división).
  final int perlasLiga;

  /// Semillas que sembró en este rebaño (de siempre y del mes).
  final int semillas;
  final int semillasMes;
  final bool esDueno;
  final bool esYo;
  final bool online;
}

class Rebano {
  Rebano(Map<String, dynamic> j)
    : id = (j['id'] as num).toInt(),
      nombre =
          (j['nombre'] as String?) ??
          Interfaz.t('rebano.rebano_datos.rebano_2', 'Rebaño'),
      codigo = (j['codigo'] as String?) ?? '',
      perlas = (j['perlas'] as num?)?.toInt() ?? 0,
      rango = (j['rango'] as num?)?.toInt() ?? 1,
      soyDueno = j['soy_dueno'] == true,
      puesto = (j['puesto'] as num?)?.toInt(),
      miembros = [
        for (final m in (j['miembros'] as List? ?? const []))
          MiembroRebano(Map<String, dynamic>.from(m as Map)),
      ],
      solicitudes = [
        for (final s in (j['solicitudes'] as List? ?? const []))
          Solicitud(Map<String, dynamic>.from(s as Map)),
      ];

  final int id;
  final String nombre;
  final String codigo;
  final int perlas;
  final int rango;
  final bool soyDueno;

  /// Puesto en el ranking de rebaños de la liga.
  final int? puesto;
  final List<MiembroRebano> miembros;

  /// Pedidos para entrar (solo le llegan al pastor).
  final List<Solicitud> solicitudes;
}

/// Alguien que pidió entrar al rebaño.
class Solicitud {
  Solicitud(Map<String, dynamic> j)
    : pid = j['pid'] as String,
      nombre =
          (j['nombre'] as String?) ??
          Interfaz.t('rebano.rebano_datos.jugador_2', 'Jugador'),
      personaje = (j['personaje'] as String?) ?? 'ovejita',
      color = j['color'] as String?,
      perlas = (j['perlas'] as num?)?.toInt() ?? 0;

  final String pid;
  final String nombre;
  final String personaje;
  final String? color;
  final int perlas;
}

/// Ficha pública de un rebaño (`rebano_ver`).
class FichaRebano {
  FichaRebano(Map<String, dynamic> j)
    : rebano = Rebano(j),
      rangos = RangosRebano(j['rangos']),
      maxMiembros = (j['max_miembros'] as num?)?.toInt() ?? 20,
      esMio = j['es_mio'] == true,
      yaPedi = j['ya_pedi'] == true,
      puedoPedir = j['puedo_pedir'] == true,
      semillas = (j['semillas'] as num?)?.toInt() ?? 0,
      semillasMes = (j['semillas_mes'] as num?)?.toInt() ?? 0,
      titulo = Map<String, dynamic>.from(j['titulo'] as Map? ?? const {});

  final Rebano rebano;

  /// Semillas del rebaño: de siempre (dan el título) y del mes.
  final int semillas;
  final int semillasMes;

  /// Título por las semillas (nombre, color e ícono, del servidor).
  final Map<String, dynamic> titulo;
  final RangosRebano rangos;
  final int maxMiembros;
  final bool esMio;
  final bool yaPedi;
  final bool puedoPedir;
}

class InvitacionRebano {
  InvitacionRebano(Map<String, dynamic> j)
    : id = (j['id'] as num).toInt(),
      nombre =
          (j['nombre'] as String?) ??
          Interfaz.t('rebano.rebano_datos.rebano_3', 'Rebaño'),
      perlas = (j['perlas'] as num?)?.toInt() ?? 0,
      rango = (j['rango'] as num?)?.toInt() ?? 1,
      miembros = (j['miembros'] as num?)?.toInt() ?? 0,
      de =
          (j['de'] as String?) ??
          Interfaz.t('rebano.rebano_datos.un_jugador', 'Un jugador');

  final int id;
  final String nombre;
  final int perlas;
  final int rango;
  final int miembros;
  final String de;
}

/// Respuesta de `rebano_mio`: mi rebaño (o null) y las invitaciones.
class DatosRebano {
  DatosRebano(Object? data)
    : rebano = data is Map && data['rebano'] is Map
          ? Rebano(Map<String, dynamic>.from(data['rebano'] as Map))
          : null,
      rangos = RangosRebano(data is Map ? data['rangos'] : null),
      maxMiembros = data is Map
          ? (data['max_miembros'] as num?)?.toInt() ?? 20
          : 20,
      invitaciones = [
        for (final i
            in ((data is Map ? data['invitaciones'] : null) as List? ??
                const []))
          InvitacionRebano(Map<String, dynamic>.from(i as Map)),
      ];

  final Rebano? rebano;
  final RangosRebano rangos;
  final int maxMiembros;
  final List<InvitacionRebano> invitaciones;
}

/// Un rebaño en el ranking de la liga.
class FilaRebano {
  FilaRebano(Map<String, dynamic> j)
    : id = (j['id'] as num?)?.toInt() ?? 0,
      puesto = (j['puesto'] as num?)?.toInt() ?? 0,
      nombre =
          (j['nombre'] as String?) ??
          Interfaz.t('rebano.rebano_datos.rebano_4', 'Rebaño'),
      perlas = (j['perlas'] as num?)?.toInt() ?? 0,
      rango = (j['rango'] as num?)?.toInt() ?? 1,
      miembros = (j['miembros'] as num?)?.toInt() ?? 0,
      esMio = j['es_mio'] == true;

  final int id;
  final int puesto;
  final String nombre;
  final int perlas;
  final int rango;
  final int miembros;
  final bool esMio;
}

/// Respuesta de `rebano_ranking`.
class RankingRebanos {
  RankingRebanos(Object? data)
    : rangos = RangosRebano(data is Map ? data['rangos'] : null),
      lista = [
        for (final r
            in ((data is Map ? data['lista'] : null) as List? ?? const []))
          FilaRebano(Map<String, dynamic>.from(r as Map)),
      ],
      miPuesto = data is Map && data['mio'] is Map
          ? ((data['mio'] as Map)['puesto'] as num?)?.toInt()
          : null;

  final RangosRebano rangos;
  final List<FilaRebano> lista;
  final int? miPuesto;
}
