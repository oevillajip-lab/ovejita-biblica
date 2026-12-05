import '../../core/profile/age_group.dart';
import '../../core/interfaz/interfaz.dart';

/// Las dos ligas del modo desafío, que nunca se mezclan: hasta 11 años y
/// desde 12. Cada una lleva sus propias perlas (lo ganado en una no cuenta
/// en la otra). El emblema es contenido: se cambia el archivo sin compilar.
enum GrupoLiga {
  corderitos('assets/ligas/corderitos.png'),
  valientes('assets/ligas/valientes.png');

  const GrupoLiga(this.emblema);

  String get nombre => switch (this) {
    corderitos => Interfaz.t(
      'desafio.liga.liga_de_corderitos',
      'Liga de Corderitos',
    ),
    valientes => Interfaz.t(
      'desafio.liga.liga_de_valientes',
      'Liga de Valientes',
    ),
  };

  /// Imagen del emblema (en contenido/recursos/assets/ligas/).
  final String emblema;

  static GrupoLiga de(AgeGroup edad) => edad.isKid ? corderitos : valientes;
}

/// Divisiones dentro de cada liga. Se sube con las perlas ganadas en total
/// (gastar perlas no baja la liga). Cuántas perlas pide cada paso y los
/// nombres vienen del servidor (app_config 'ligas': umbrales, ligas,
/// divisiones), así se ajustan sin compilar: 21 pasos (seis ligas con
/// Bronce, Plata y Oro, y Diamante I, II y III).
class Liga {
  const Liga._(this.perlas, this.paso);

  factory Liga.dePerlas(int perlas) {
    final p = perlas < 0 ? 0 : perlas;
    var paso = 0;
    while (paso < ultimoPaso && p >= umbrales[paso]) {
      paso++;
    }
    return Liga._(p, paso);
  }

  /// Perlas para llegar a cada paso (del 1 al 21). Las pone el servidor.
  static List<int> umbrales = umbralesPorDefecto;

  static const umbralesPorDefecto = [
    20, 50, 100, 180, 270, 375, 500, 650, 825, 975, 1150, //
    1350, 1550, 1800, 2050, 2250, 2550, 2800, 3050, 3350, 3650,
  ];

  /// Lo que manda el servidor (app_config 'ligas'). Lo que no sirve se
  /// ignora y queda lo de siempre.
  static void configurar(Map<String, dynamic> j) {
    final u = j['umbrales'];
    if (u is List && u.length == ultimoPaso && u.every((x) => x is num)) {
      final l = [for (final x in u) (x as num).toInt()];
      var ok = l.first > 0;
      for (var i = 1; i < l.length; i++) {
        ok = ok && l[i] > l[i - 1];
      }
      if (ok) umbrales = l;
    }
    final n = j['ligas'];
    if (n is List && n.length == 7 && n.every((x) => x is String)) {
      ligas = [for (final x in n) x as String];
    }
    final d = j['divisiones'];
    if (d is List && d.length == 3 && d.every((x) => x is String)) {
      divisiones = [for (final x in d) x as String];
    }
  }

  static List<String> ligas = [
    Interfaz.t('desafio.liga.pastorcito', 'Pastorcito'),
    Interfaz.t('desafio.liga.peregrino', 'Peregrino'),
    Interfaz.t('desafio.liga.guardian', 'Guardián'),
    Interfaz.t('desafio.liga.sabio', 'Sabio'),
    Interfaz.t('desafio.liga.profeta', 'Profeta'),
    Interfaz.t('desafio.liga.rey', 'Rey'),
    Interfaz.t('desafio.liga.diamante', 'Diamante'),
  ];

  /// Nombre de cada liga en el archivo de su insignia.
  static const _archivos = [
    'pastorcito',
    'peregrino',
    'guardian',
    'sabio',
    'profeta',
    'rey',
  ];

  static List<String> divisiones = [
    Interfaz.t('desafio.liga.bronce', 'Bronce'),
    Interfaz.t('desafio.liga.plata', 'Plata'),
    Interfaz.t('desafio.liga.oro', 'Oro'),
  ];
  static const _metales = ['bronce', 'plata', 'oro'];
  static const _romanos = ['I', 'II', 'III'];

  /// 0: Pastorcito sin división; 1 a 18: las seis ligas con sus tres
  /// divisiones; 19 a 21: Diamante I, II y III.
  static const ultimoPaso = 21;

  /// Perlas ganadas en total.
  final int perlas;
  final int paso;

  bool get sinDivision => paso == 0;
  bool get esDiamante => paso > 18;
  bool get esMaxima => paso == ultimoPaso;

  /// 0 a 6 (6 = Diamante). Sirve para comparar quién está más arriba.
  int get ligaIndex => paso == 0 ? 0 : (esDiamante ? 6 : (paso - 1) ~/ 3);

  /// Bronce, Plata u Oro (0, 1, 2); en Diamante, I, II o III.
  int get division => paso == 0 ? 0 : (esDiamante ? paso - 19 : (paso - 1) % 3);

  String get liga => ligas[ligaIndex];

  /// «Pastorcito», «Peregrino Plata», «Diamante II».
  String get nombre {
    if (sinDivision) return ligas[0];
    if (esDiamante) return '${ligas[6]} ${_romanos[division]}';
    return '$liga ${divisiones[division]}';
  }

  /// Número romano que va sobre la insignia (solo Diamante).
  String? get romano => esDiamante ? _romanos[division] : null;

  /// Imagen de la insignia (en contenido/recursos/assets/insignias/).
  String get insignia {
    if (esDiamante) return 'assets/insignias/diamante.png';
    if (sinDivision) return 'assets/insignias/pastorcito-bronce.png';
    return 'assets/insignias/${_archivos[ligaIndex]}-${_metales[division]}.png';
  }

  /// Perlas con las que empieza el paso [p].
  static int inicio(int p) => p <= 0 ? 0 : umbrales[p - 1];

  /// La siguiente división (null en la máxima).
  Liga? get siguiente => esMaxima ? null : Liga.dePerlas(umbrales[paso]);

  /// Perlas que faltan para la siguiente división (null en la máxima).
  int? get faltan => esMaxima ? null : umbrales[paso] - perlas;

  /// Avance dentro de la división actual, de 0 a 1.
  double get progreso => esMaxima
      ? 1
      : (perlas - inicio(paso)) / (umbrales[paso] - inicio(paso)).toDouble();
}
