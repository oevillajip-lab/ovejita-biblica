import '../../core/profile/age_group.dart';

/// Las dos ligas del modo desafío, que nunca se mezclan: hasta 11 años y
/// desde 12. Cada una lleva sus propias perlas (lo ganado en una no cuenta
/// en la otra). El emblema es contenido: se cambia el archivo sin compilar.
enum GrupoLiga {
  corderitos('Liga de Corderitos', 'assets/ligas/corderitos.png'),
  valientes('Liga de Valientes', 'assets/ligas/valientes.png');

  const GrupoLiga(this.nombre, this.emblema);

  final String nombre;

  /// Imagen del emblema (en contenido/recursos/assets/ligas/).
  final String emblema;

  static GrupoLiga de(AgeGroup edad) => edad.isKid ? corderitos : valientes;
}

/// Divisiones dentro de cada liga. Se sube con las perlas ganadas en total (gastar
/// perlas no baja la liga, y por ahora nunca se baja): cada 5 perlas, una
/// división. Con menos de 5 se es Pastorcito sin división; después vienen
/// Pastorcito, Peregrino, Guardián, Sabio, Profeta y Rey en Bronce, Plata y
/// Oro, y al final Diamante I, II y III (desde ahí las perlas siguen
/// sumando).
class Liga {
  const Liga._(this.perlas, this.paso);

  factory Liga.dePerlas(int perlas) {
    final p = perlas < 0 ? 0 : perlas;
    final paso = p ~/ perlasPorPaso;
    return Liga._(p, paso > ultimoPaso ? ultimoPaso : paso);
  }

  static const perlasPorPaso = 5;

  static const ligas = [
    'Pastorcito',
    'Peregrino',
    'Guardián',
    'Sabio',
    'Profeta',
    'Rey',
    'Diamante',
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

  static const divisiones = ['Bronce', 'Plata', 'Oro'];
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

  /// La siguiente división (null en la máxima).
  Liga? get siguiente =>
      esMaxima ? null : Liga.dePerlas((paso + 1) * perlasPorPaso);

  /// Perlas que faltan para la siguiente división (null en la máxima).
  int? get faltan => esMaxima ? null : (paso + 1) * perlasPorPaso - perlas;

  /// Avance dentro de la división actual, de 0 a 1.
  double get progreso =>
      esMaxima ? 1 : (perlas - paso * perlasPorPaso) / perlasPorPaso.toDouble();
}
