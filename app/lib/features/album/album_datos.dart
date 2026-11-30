import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/resources/recursos.dart';

/// Una pestaña del álbum (orden, nombre y color vienen de album.json).
class PestanaAlbum {
  const PestanaAlbum(this.tipo, this.nombre, this.color);

  /// personajes, historias, accesorios o numeros.
  final String tipo;
  final String nombre;
  final Color color;
}

/// Texto de la ficha de un personaje.
class FichaPersonaje {
  const FichaPersonaje(this.texto, this.cita);

  final String texto;

  /// Dónde está en la Biblia (por ejemplo "Génesis 6–9").
  final String? cita;
}

/// Diseño y textos del álbum, del servidor (assets/album/album.json y
/// fichas.json): imágenes, pestañas y fichas se cambian sin compilar.
class AlbumDatos {
  const AlbumDatos({
    required this.tapa,
    required this.pagina,
    required this.marco,
    required this.titulo,
    required this.porPagina,
    required this.columnas,
    required this.avisoDescubrir,
    required this.pestanas,
    required this.personajes,
    required this.accesorios,
  });

  final String tapa;
  final String pagina;
  final String marco;
  final String titulo;
  final int porPagina;

  /// Figuritas por fila (se agrandan para llenar la página).
  final int columnas;
  final String avisoDescubrir;
  final List<PestanaAlbum> pestanas;
  final Map<String, FichaPersonaje> personajes;
  final Map<String, String> accesorios;

  static Future<AlbumDatos>? _cargando;

  /// Lee el álbum (una vez; si falla, se reintenta en la próxima llamada).
  static Future<AlbumDatos> load() =>
      _cargando ??= _leer().catchError((Object error) {
        _cargando = null;
        throw error;
      });

  static Future<AlbumDatos> _leer() async {
    final a = jsonDecode(
      await Recursos.instance.texto('assets/album/album.json'),
    ) as Map<String, dynamic>;
    final f = jsonDecode(
      await Recursos.instance.texto('assets/album/fichas.json'),
    ) as Map<String, dynamic>;
    return AlbumDatos.desdeJson(a, f);
  }

  factory AlbumDatos.desdeJson(
    Map<String, dynamic> a,
    Map<String, dynamic> f,
  ) => AlbumDatos(
    tapa: a['tapa'] as String,
    pagina: a['pagina'] as String,
    marco: a['marco'] as String,
    titulo: a['titulo'] as String? ?? 'Mi álbum',
    porPagina: (a['por_pagina'] as num?)?.toInt() ?? 6,
    columnas: ((a['columnas'] as num?)?.toInt() ?? 2).clamp(1, 4),
    avisoDescubrir:
        a['aviso_descubrir'] as String? ??
        '¡Descubriste nuevos personajes de la Biblia!',
    pestanas: [
      for (final p in a['pestanas'] as List)
        PestanaAlbum(
          (p as Map)['tipo'] as String,
          p['nombre'] as String,
          colorDeTexto(p['color'] as String?),
        ),
    ],
    personajes: {
      for (final e
          in ((f['personajes'] as Map?) ?? const {})
              .cast<String, dynamic>()
              .entries)
        e.key: FichaPersonaje(
          (e.value as Map)['texto'] as String,
          e.value['cita'] as String?,
        ),
    },
    accesorios: ((f['accesorios'] as Map?) ?? const {})
        .cast<String, dynamic>()
        .map((k, v) => MapEntry(k, v as String)),
  );

  /// "#RRGGBB" → color (dorado si no se entiende).
  static Color colorDeTexto(String? hex) {
    final limpio = hex?.replaceFirst('#', '');
    final n = limpio == null || limpio.length != 6
        ? null
        : int.tryParse(limpio, radix: 16);
    return n == null ? const Color(0xFFC9A54C) : Color(0xFF000000 | n);
  }
}
