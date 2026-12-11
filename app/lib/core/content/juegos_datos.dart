import 'dart:async';
import 'dart:convert';

import '../errores/errores.dart';
import '../resources/recursos.dart';

/// Qué dibujos usa cada juego. Vive en el servidor
/// (contenido/recursos/assets/juegos/juegos.json): sumar o cambiar dibujos
/// de un juego no necesita compilar.
class JuegosDatos {
  JuegosDatos._();

  static Map<String, dynamic> _datos = const {};
  static Future<void>? _cargando;
  static const _archivo = 'assets/juegos/juegos.json';

  /// Versión (hash del servidor) que se leyó; null si se leyó una copia
  /// vieja mientras bajaba la nueva.
  static String? _huella;

  /// Lee el archivo. Si el servidor ya tiene otra versión que la leída, la
  /// vuelve a leer: los cambios de contenido llegan sin cerrar la app.
  static Future<void> load() {
    final ahora = Recursos.instance.huella(_archivo);
    if (_cargando != null &&
        _huella != null &&
        ahora != null &&
        ahora != _huella) {
      _cargando = null;
    }
    return _cargando ??= _leer();
  }

  static Future<void> _leer() async {
    final recursos = Recursos.instance;
    final huella = recursos.huella(_archivo);
    try {
      _datos =
          jsonDecode(await recursos.texto(_archivo)) as Map<String, dynamic>;
      if (recursos.tiene([_archivo])) {
        _huella = huella;
      } else {
        // Se leyó la copia del APK porque la nueva todavía baja: apenas
        // termine, se vuelve a leer (si no, quedaba la vieja toda la sesión).
        _huella = null;
        unawaited(
          recursos.obtener(_archivo).then((_) {
            _cargando = null;
            return load();
          }),
        );
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'juegos_datos.leer');
      _cargando = null;
    }
  }

  /// Valor por ruta con puntos ('encuentra.animales').
  static Object? _en(String ruta) {
    Object? v = _datos;
    for (final parte in ruta.split('.')) {
      if (v is! Map) return null;
      v = v[parte];
    }
    return v;
  }

  /// Lista de textos (vacía si no está).
  static List<String> lista(String ruta) =>
      ((_en(ruta) as List?) ?? const []).cast<String>();

  /// Mapa (vacío si no está).
  static Map<String, dynamic> mapa(String ruta) =>
      Map<String, dynamic>.from((_en(ruta) as Map?) ?? const {});

  /// Texto (null si no está).
  static String? texto(String ruta) => _en(ruta) as String?;

  /// Número suelto ([defecto] si no está).
  static double numero(String ruta, double defecto) =>
      (_en(ruta) as num?)?.toDouble() ?? defecto;

  /// Lista de números (vacía si no está).
  static List<int> numeros(String ruta) => [
    for (final n in (_en(ruta) as List?) ?? const []) (n as num).toInt(),
  ];
}
