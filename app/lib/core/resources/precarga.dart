import 'dart:convert';

import 'package:flutter/services.dart';

import '../errores/errores.dart';

/// Textos del contenido que trae el APK (assets/precarga/precarga.json, lo
/// arma scripts/precarga.py al compilar). Se usan mientras no está la
/// versión del servidor: así el juego abre sin conexión la primera vez.
class Precarga {
  Precarga._();

  static Future<Map<String, String>>? _mapa;

  /// Los bytes de [clave] si el APK la trae; si no, null.
  static Future<Uint8List?> bytes(String clave, AssetBundle? bundle) async {
    final mapa = await (_mapa ??= _leer(bundle));
    final texto = mapa[clave];
    return texto == null ? null : Uint8List.fromList(utf8.encode(texto));
  }

  static Future<Map<String, String>> _leer(AssetBundle? bundle) async {
    try {
      final j = jsonDecode(
        await (bundle ?? rootBundle).loadString(
          'assets/precarga/precarga.json',
        ),
      );
      return j is Map
          ? {for (final e in j.entries) '${e.key}': '${e.value}'}
          : const {};
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'precarga.leer');
      return const {};
    }
  }
}
