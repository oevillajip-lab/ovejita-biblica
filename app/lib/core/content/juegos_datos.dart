import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../resources/recursos.dart';

/// Qué dibujos usa cada juego. Vive en el servidor
/// (contenido/recursos/assets/juegos/juegos.json): sumar o cambiar dibujos
/// de un juego no necesita compilar.
class JuegosDatos {
  JuegosDatos._();

  static Map<String, dynamic> _datos = const {};
  static Future<void>? _cargando;

  /// Lee el archivo (una vez; si falla, se reintenta en la próxima llamada).
  static Future<void> load() => _cargando ??= _leer();

  static Future<void> _leer() async {
    try {
      _datos = jsonDecode(
        await Recursos.instance.texto('assets/juegos/juegos.json'),
      ) as Map<String, dynamic>;
    } catch (error) {
      debugPrint('JuegosDatos: no se pudo leer ($error)');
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
