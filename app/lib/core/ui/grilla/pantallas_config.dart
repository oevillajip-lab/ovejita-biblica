import 'dart:convert';

import '../../errores/errores.dart';
import '../../resources/recursos.dart';

/// Cómo se ve un botón según el contenido (assets/pantallas/pantallas.json).
class BotonConfig {
  const BotonConfig({this.titulo, this.icono, this.orden, this.visible = true});

  final String? titulo;
  final String? icono;
  final int? orden;
  final bool visible;
}

/// Grillas de botones de cada pantalla, desde el contenido (sin compilar).
class PantallasConfig {
  PantallasConfig._();

  static Future<Map<String, dynamic>>? _carga;

  static Future<Map<String, dynamic>> _leer() async {
    try {
      final j = jsonDecode(
        await Recursos.instance.texto('assets/pantallas/pantallas.json'),
      );
      return j is Map ? Map<String, dynamic>.from(j) : const {};
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'pantallas_config.leer');
      return const {};
    }
  }

  /// Columnas pedidas para [pantalla] (3 si no dice).
  static Future<int> columnas(String pantalla) async {
    final p = (await (_carga ??= _leer()))[pantalla];
    return p is Map ? (p['columnas'] as num?)?.toInt() ?? 3 : 3;
  }

  /// Lo que dice el contenido de cada botón de [pantalla].
  static Future<Map<String, BotonConfig>> botones(String pantalla) async {
    final p = (await (_carga ??= _leer()))[pantalla];
    final b = p is Map ? p['botones'] : null;
    if (b is! Map) return const {};
    return {
      for (final e in b.entries)
        if (e.value is Map)
          '${e.key}': BotonConfig(
            titulo: (e.value as Map)['titulo'] as String?,
            icono: (e.value as Map)['icono'] as String?,
            orden: ((e.value as Map)['orden'] as num?)?.toInt(),
            visible: (e.value as Map)['visible'] != false,
          ),
    };
  }
}
