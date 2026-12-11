// Aventura: lo que se lee del contenido (juegos.json → aventura).
part of '../aventura_game.dart';

/// «#RRGGBB» o «#AARRGGBB».
Color _color(Object? v, Color defecto) {
  if (v is! String || !v.startsWith('#')) return defecto;
  final h = v.substring(1);
  final n = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
  return n == null ? defecto : Color(n);
}

double _num(Map<String, dynamic> m, String k, double d) =>
    (m[k] as num?)?.toDouble() ?? d;

/// Cada cosa que aparece en el camino.
class _Objeto {
  _Objeto(Map<String, dynamic> m)
    : dibujo = '${m['dibujo'] ?? ''}',
      ancho = _num(m, 'ancho', 0.1),
      alto = _num(m, 'alto', 0.1),
      anim = '${m['anim'] ?? 'ninguna'}',
      dano = m['dano'] == true,
      animal = m['animal'] == true,
      impulso = _num(m, 'impulso', 0),
      camina = _num(m, 'camina', 0),
      rueda = _num(m, 'rueda', 0),
      vuela = _num(m, 'vuela', 0),
      cae = m['cae'] == true,
      empuja = _num(m, 'empuja', 0),
      frena = _num(m, 'frena', 0),
      premio = m['premio'] as String?;

  final String dibujo;
  final double ancho, alto;

  /// gelatina, gira, late, flota, tiembla o ninguna.
  final String anim;

  /// Lastima al tocarlo.
  final bool dano;

  /// Los animales son buenos: no lastiman y saltar encima impulsa.
  final bool animal;
  final double impulso;

  /// Se mueve caminando (ida y vuelta) o rodando hacia la ovejita.
  final double camina, rueda;

  /// Anda por el aire, a esta altura sobre el piso.
  final double vuela;

  /// Cae desde arriba cuando la ovejita se acerca.
  final bool cae;

  /// Viento: empuja hacia atrás. Charco: frena.
  final double empuja, frena;

  /// espiga, talento, mana o estrella.
  final String? premio;
}

class _Suelo {
  _Suelo(Map<String, dynamic> m)
    : arriba = _color(m['arriba'], const Color(0xFF7CC24A)),
      tierra = _color(m['tierra'], const Color(0xFF9A6A45)),
      borde = _color(m['borde'], const Color(0xFF3E6B24)),
      detalle = _color(m['detalle'], const Color(0xFF86592F)),
      dibujo = '${m['dibujo'] ?? 'puntos'}';

  final Color arriba, tierra, borde, detalle;

  /// puntos, grietas o ladrillos.
  final String dibujo;
}

class _Cielo {
  _Cielo(Map<String, dynamic> m)
    : arriba = _color(m['arriba'], const Color(0xFF52B2E4)),
      abajo = _color(m['abajo'], const Color(0xFFCDEEFF)),
      astro = '${m['astro'] ?? 'sol'}',
      estrellas = m['estrellas'] == true;

  final Color arriba, abajo;

  /// sol, luna o ninguno: va siempre con la ovejita.
  final String astro;
  final bool estrellas;
}

class _Nivel {
  _Nivel(Map<String, dynamic> m, Map<String, double> piezasComunes)
    : id = '${m['id'] ?? ''}',
      titulo = '${m['titulo'] ?? ''}',
      referencia = '${m['referencia'] ?? ''}',
      historia = '${m['historia'] ?? ''}',
      fondo = '${m['fondo'] ?? ''}',
      franja = m['franja'] as String?,
      altoFranja = _num(m, 'alto_franja', 0.42),
      tinte = m['tinte'] == null
          ? null
          : _color(m['tinte'], Colors.transparent),
      suelo = '${m['suelo'] ?? 'pasto'}',
      cielo = '${m['cielo'] ?? 'dia'}',
      largo = _num(m, 'largo', 30),
      dificultad = _num(m, 'dificultad', 0.2).clamp(0.0, 1.0),
      obstaculos = [for (final o in m['obstaculos'] as List? ?? []) '$o'],
      animales = [for (final o in m['animales'] as List? ?? []) '$o'],
      premios = _pesos(m['premios']) ?? const {'espiga': 12, 'talento': 1},
      piezas = _pesos(m['piezas']) ?? piezasComunes,
      meta = '${m['meta'] ?? 'carpa'}';

  final String id, titulo, referencia, historia, suelo, cielo, meta;

  /// Paisaje entero (con su cielo; vacío si no hay).
  final String fondo;

  /// Paisaje sin cielo que va abajo, sobre el cielo del juego (así se ve el
  /// sol o la luna que acompaña); ocupa [altoFranja] de la pantalla.
  final String? franja;
  final double altoFranja;
  final Color? tinte;
  final double largo, dificultad;
  final List<String> obstaculos, animales;
  final Map<String, double> premios, piezas;

  static Map<String, double>? _pesos(Object? v) => v is Map
      ? {
          for (final e in v.entries)
            if (e.value is num) '${e.key}': (e.value as num).toDouble(),
        }
      : null;
}

/// Todo lo de la aventura, leído una vez por partida.
class _Datos {
  _Datos()
    : _m = JuegosDatos.mapa('aventura'),
      fisica = Map<String, dynamic>.from(
        JuegosDatos.mapa('aventura')['fisica'] as Map? ?? const {},
      );

  final Map<String, dynamic> _m;
  final Map<String, dynamic> fisica;

  late final Map<String, _Objeto> objetos = {
    for (final e in (_m['objetos'] as Map? ?? const {}).entries)
      '${e.key}': _Objeto(Map<String, dynamic>.from(e.value as Map)),
  };

  late final Map<String, _Suelo> suelos = {
    for (final e in (_m['suelos'] as Map? ?? const {}).entries)
      '${e.key}': _Suelo(Map<String, dynamic>.from(e.value as Map)),
  };

  late final Map<String, _Cielo> cielos = {
    for (final e in (_m['cielos'] as Map? ?? const {}).entries)
      '${e.key}': _Cielo(Map<String, dynamic>.from(e.value as Map)),
  };

  late final List<_Nivel> niveles = [
    for (final n in _m['niveles'] as List? ?? const [])
      _Nivel(
        Map<String, dynamic>.from(n as Map),
        _Nivel._pesos(_m['piezas_comunes']) ?? const {'llano': 1},
      ),
  ];

  double f(String k, double d) => _num(fisica, k, d);
}
