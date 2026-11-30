import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../resources/recursos.dart';

/// Un personaje bíblico del álbum. La imagen va sin texto y el nombre se
/// dibuja aparte como texto real (editable).
class Personaje {
  const Personaje(this.id, this.nombre, {this.zona, this.paraChicos = false});

  final String id;
  final String nombre;

  /// Zona del mapa donde se descubre.
  final String? zona;

  /// Aparece en las preguntas con dibujos para los más chicos (3 a 6 años).
  final bool paraChicos;

  String get imagen => 'assets/personajes/$id.png';
}

/// Personajes y escenas del juego. Viven en el servidor
/// (contenido/recursos/assets/personajes/personajes.json y
/// assets/escenas/escenas.json): se agregan o cambian sin compilar.
class Personajes {
  Personajes._();

  static List<Personaje> _lista = const [];
  static Map<String, String> _escenas = const {};
  static Future<void>? _cargando;

  /// Lee las listas (una vez; si falla, se reintenta en la próxima llamada).
  static Future<void> load() => _cargando ??= _leer();

  static Future<void> _leer() async {
    try {
      final p = jsonDecode(
        await Recursos.instance.texto('assets/personajes/personajes.json'),
      ) as Map<String, dynamic>;
      _lista = [
        for (final x in p['personajes'] as List)
          Personaje(
            (x as Map)['id'] as String,
            x['nombre'] as String,
            zona: x['zona'] as String?,
            paraChicos: x['chicos'] as bool? ?? false,
          ),
      ];
      final e = jsonDecode(
        await Recursos.instance.texto('assets/escenas/escenas.json'),
      ) as Map<String, dynamic>;
      _escenas = {
        for (final x in (e['escenas'] as Map<String, dynamic>).entries)
          x.key: x.value as String,
      };
    } catch (error) {
      debugPrint('Personajes: no se pudieron leer ($error)');
      _cargando = null;
    }
  }
}

/// Todos los personajes del álbum, en orden.
List<Personaje> get personajes => Personajes._lista;

/// Personajes que se descubren en cada zona del mapa, en orden.
Map<String, List<String>> get personajesPorZona {
  final porZona = <String, List<String>>{};
  for (final p in Personajes._lista) {
    final zona = p.zona;
    if (zona != null) (porZona[zona] ??= []).add(p.id);
  }
  return porZona;
}

/// Escenas completas (rompecabezas): id del archivo y nombre.
Map<String, String> get escenas => Personajes._escenas;
