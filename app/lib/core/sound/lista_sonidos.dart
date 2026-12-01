import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../resources/recursos.dart';

const _ruta = 'assets/sonidos/sonidos.json';

/// sonidos.json para sonidos y música: el que trae el juego como base y,
/// encima, el del servidor. Lo que el servidor define manda; lo que todavía
/// no conoce (por ejemplo un sonido nuevo que llegó con una versión de la
/// app) sale del que trae el juego, así nunca queda mudo.
Future<Map<String, dynamic>> leerListaSonidos() async {
  final base =
      jsonDecode(await rootBundle.loadString(_ruta)) as Map<String, dynamic>;
  try {
    final servidor = jsonDecode(
      await Recursos.instance.texto(_ruta),
    ) as Map<String, dynamic>;
    return combinarListas(base, servidor);
  } on Object catch (error) {
    // Sin la del servidor (por ejemplo, sin conexión y sin descargar), la
    // del juego alcanza.
    debugPrint('Sonidos: se usa la lista del juego ($error)');
    return base;
  }
}

/// Une [encima] sobre [base]: las secciones se combinan clave por clave y
/// los valores de [encima] reemplazan a los de [base] (las listas, enteras).
@visibleForTesting
Map<String, dynamic> combinarListas(
  Map<String, dynamic> base,
  Map<String, dynamic> encima,
) {
  final out = Map<String, dynamic>.from(base);
  for (final e in encima.entries) {
    final antes = out[e.key];
    final valor = e.value;
    out[e.key] = antes is Map && valor is Map
        ? combinarListas(
            Map<String, dynamic>.from(antes),
            Map<String, dynamic>.from(valor),
          )
        : valor;
  }
  return out;
}
