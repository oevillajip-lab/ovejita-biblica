import 'dart:convert';

import '../../core/resources/recursos.dart';
import '../../core/interfaz/interfaz.dart';

/// Una pestaña del álbum (orden y nombre vienen de album.json).
class PestanaAlbum {
  const PestanaAlbum(this.tipo, this.nombre);

  /// personajes, historias, accesorios o numeros.
  final String tipo;
  final String nombre;
}

/// Texto de la ficha de un personaje.
class FichaPersonaje {
  const FichaPersonaje(this.texto, this.cita);

  final String texto;

  /// Dónde está en la Biblia (por ejemplo "Génesis 6–9").
  final String? cita;
}

/// Armado y textos del álbum, del servidor (assets/album/album.json y
/// fichas.json): pestañas, páginas y fichas se cambian sin compilar. Los
/// colores salen del diseño del juego (normal o niños).
class AlbumDatos {
  const AlbumDatos({
    required this.porPagina,
    required this.columnas,
    required this.avisoDescubrir,
    required this.pestanas,
    required this.personajes,
    required this.accesorios,
  });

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
    porPagina: ((a['por_pagina'] as num?)?.toInt() ?? 6).clamp(1, 12),
    columnas: ((a['columnas'] as num?)?.toInt() ?? 2).clamp(1, 4),
    avisoDescubrir:
        a['aviso_descubrir'] as String? ??
        Interfaz.t(
          'album.album_datos.descubriste_nuevos_personajes_de_la_biblia',
          '¡Descubriste nuevos personajes de la Biblia!',
        ),
    pestanas: [
      for (final p in a['pestanas'] as List)
        PestanaAlbum((p as Map)['tipo'] as String, p['nombre'] as String),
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
}
