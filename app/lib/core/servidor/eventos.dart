import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../errores/errores.dart';
import '../guias/guias.dart';

/// Un evento del servidor: premio extra (×2, ×3…) o maratón con ranking.
class Evento {
  const Evento({
    required this.id,
    required this.tipo,
    required this.juego,
    required this.multiplicador,
    required this.titulo,
    required this.mensaje,
    required this.imagen,
    required this.hasta,
    required this.misPuntos,
  });

  final int id;

  /// multiplicador o maraton.
  final String tipo;

  /// Id del juego (trivia, girar, aventura, honda…) o «todos».
  final String juego;
  final double multiplicador;
  final String titulo;
  final String mensaje;
  final String? imagen;
  final DateTime hasta;
  final int? misPuntos;

  bool get esMaraton => tipo == 'maraton';

  bool paraJuego(String id) => juego == id || juego == 'todos';

  /// «×3» (sin decimales si es entero).
  String get etiqueta => multiplicador == multiplicador.roundToDouble()
      ? '×${multiplicador.round()}'
      : '×${multiplicador.toStringAsFixed(1).replaceFirst('.', ',')}';

  factory Evento.desdeJson(Map<String, dynamic> j) => Evento(
    id: (j['id'] as num).toInt(),
    tipo: j['tipo'] as String,
    juego: j['juego'] as String,
    multiplicador: (j['multiplicador'] as num?)?.toDouble() ?? 1,
    titulo: (j['titulo'] as String?) ?? '',
    mensaje: (j['mensaje'] as String?) ?? '',
    imagen: j['imagen'] as String?,
    hasta: DateTime.tryParse('${j['hasta']}')?.toLocal() ?? DateTime.now(),
    misPuntos: (j['mis_puntos'] as num?)?.toInt(),
  );
}

/// Aviso del servidor para la tarjeta del inicio.
class Anuncio {
  const Anuncio({
    required this.id,
    required this.titulo,
    required this.texto,
    required this.imagen,
    this.guia,
    this.abrir = false,
    this.pasos = const [],
    this.regalo,
    this.cobrado = false,
    this.lugar,
    this.cadaVez = false,
  });

  /// Lugar del juego donde sale al entrar (clave de guias.json, o
  /// «juego:*» para cualquier juego). Sin lugar, va al inicio.
  final String? lugar;

  /// Sale en cada visita (una vez por sesión) mientras esté activo.
  final bool cadaVez;

  /// Este aviso es para el lugar [clave].
  bool esDe(String clave) =>
      lugar == clave || (lugar == 'juego:*' && clave.startsWith('juego:'));

  final int id;
  final String titulo;
  final String texto;
  final String? imagen;

  /// Guía por pasos que abre este aviso (guias.json, sección «guias»).
  final String? guia;

  /// La guía (o las páginas) sale sola al entrar (una vez).
  final bool abrir;

  /// Páginas de la ventana, escritas en el aviso (como las de las guías).
  final List<PasoGuia> pasos;

  /// Regalo que se cobra desde la ventana: {talentos, espigas, lamparas}.
  final Map<String, int>? regalo;

  /// Ya cobró el regalo.
  final bool cobrado;

  /// Tiene ventana para abrir (páginas propias o una guía).
  bool get tieneVentana => pasos.isNotEmpty || guia != null;

  factory Anuncio.desdeJson(Map<String, dynamic> j) => Anuncio(
    id: (j['id'] as num).toInt(),
    titulo: (j['titulo'] as String?) ?? '',
    texto: (j['texto'] as String?) ?? '',
    imagen: j['imagen'] as String?,
    guia: j['guia'] as String?,
    abrir: j['abrir'] == true,
    pasos: [
      for (final p in (j['pasos'] as List?) ?? const [])
        if (p is Map) PasoGuia.desdeJson(Map<String, dynamic>.from(p)),
    ],
    regalo: switch (j['regalo']) {
      final Map r => {
        for (final e in r.entries)
          if (e.value is num) '${e.key}': (e.value as num).toInt(),
      },
      _ => null,
    },
    cobrado: j['cobrado'] == true,
    lugar: switch (j['lugar']) {
      final String l when l.isNotEmpty => l,
      _ => null,
    },
    cadaVez: j['cada_vez'] == true,
  );
}

/// Misión extra de una zona de la Aventura, anunciada desde el servidor.
class MisionSecreta {
  const MisionSecreta({
    required this.id,
    required this.zona,
    required this.parada,
    required this.titulo,
    required this.texto,
    this.x,
    this.y,
    this.premio = const {},
  });

  final int id;
  final String zona;

  /// Parada de la zona cuyos juegos y lectura usa.
  final int parada;
  final String titulo;
  final String texto;

  /// Dónde sale el «!» sobre el mapa de la zona (0 a 1); null = junto a su
  /// parada.
  final double? x;
  final double? y;

  /// {talentos, espigas, lamparas, pasos}.
  final Map<String, int> premio;

  factory MisionSecreta.desdeJson(Map<String, dynamic> j) => MisionSecreta(
    id: (j['id'] as num).toInt(),
    zona: (j['zona'] as String?) ?? '',
    parada: (j['parada'] as num?)?.toInt() ?? 0,
    titulo: (j['titulo'] as String?) ?? '',
    texto: (j['texto'] as String?) ?? '',
    x: (j['x'] as num?)?.toDouble(),
    y: (j['y'] as num?)?.toDouble(),
    premio: switch (j['premio']) {
      final Map r => {
        for (final e in r.entries)
          if (e.value is num) '${e.key}': (e.value as num).toInt(),
      },
      _ => const {},
    },
  );
}

/// Eventos y avisos activos del servidor (se cargan al entrar al inicio y
/// cada pocos minutos). Sin conexión queda lo último que se vio.
class EventosServidor extends ChangeNotifier {
  EventosServidor._();

  static final instancia = EventosServidor._();

  List<Evento> _eventos = const [];
  List<Anuncio> _anuncios = const [];

  List<Evento> get eventos => [
    for (final e in _eventos)
      if (e.hasta.isAfter(DateTime.now())) e,
  ];
  List<MisionSecreta> _misiones = const [];

  /// Avisos del inicio (los de un lugar salen al entrar ahí).
  List<Anuncio> get anuncios => [
    for (final a in _anuncios)
      if (a.lugar == null) a,
  ];

  /// Avisos que salen al entrar al lugar [clave].
  List<Anuncio> anunciosDe(String clave) => [
    for (final a in _anuncios)
      if (a.esDe(clave)) a,
  ];

  /// Misiones secretas activas que todavía no se hicieron.
  List<MisionSecreta> get misiones => _misiones;

  List<MisionSecreta> misionesDe(String zona) => [
    for (final m in _misiones)
      if (m.zona == zona) m,
  ];

  /// El mayor premio extra activo para un juego (1 si no hay).
  double multiplicadorDe(String juego) {
    var m = 1.0;
    for (final e in eventos) {
      if (!e.esMaraton && e.paraJuego(juego) && e.multiplicador > m) {
        m = e.multiplicador;
      }
    }
    return m;
  }

  /// El evento con premio extra de ese juego (para la etiqueta «×3»).
  Evento? premioDe(String juego) {
    Evento? mejor;
    for (final e in eventos) {
      if (!e.esMaraton &&
          e.paraJuego(juego) &&
          e.multiplicador > (mejor?.multiplicador ?? 1)) {
        mejor = e;
      }
    }
    return mejor;
  }

  /// La maratón activa de ese juego, si hay.
  Evento? maratonDe(String juego) =>
      eventos.where((e) => e.esMaraton && e.paraJuego(juego)).firstOrNull;

  Future<void> cargar(SupabaseClient cliente) async {
    try {
      final ev = await cliente.rpc<dynamic>('eventos_activos');
      final an = await cliente.rpc<dynamic>('anuncios_activos');
      _eventos = [
        if (ev is List)
          for (final j in ev)
            Evento.desdeJson(Map<String, dynamic>.from(j as Map)),
      ];
      _anuncios = [
        if (an is List)
          for (final j in an)
            Anuncio.desdeJson(Map<String, dynamic>.from(j as Map)),
      ];
      notifyListeners();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'eventos.cargar');
    }
    await cargarMisiones(cliente);
  }

  Future<void> cargarMisiones(SupabaseClient cliente) async {
    try {
      final ms = await cliente.rpc<dynamic>('misiones_secretas_activas');
      _misiones = [
        if (ms is List)
          for (final j in ms)
            MisionSecreta.desdeJson(Map<String, dynamic>.from(j as Map)),
      ];
      notifyListeners();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'eventos.cargarMisiones');
    }
  }

  /// Termina una misión secreta. Devuelve la respuesta del servidor (con
  /// el premio y los totales) o null sin conexión.
  Future<Map<String, dynamic>?> completarMision(
    SupabaseClient cliente,
    int id,
    int estrellas,
  ) async {
    try {
      final r = await cliente.rpc<dynamic>(
        'mision_secreta_completar',
        params: {'p_id': id, 'p_estrellas': estrellas},
      );
      if (r is! Map) return null;
      final m = Map<String, dynamic>.from(r);
      if (m['ok'] == true || m['reason'] == 'ya_hecha') {
        _misiones = [
          for (final x in _misiones)
            if (x.id != id) x,
        ];
        notifyListeners();
      }
      return m;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'eventos.completarMision');
      return null;
    }
  }

  /// Cierra la tarjeta de un aviso (no vuelve a salir).
  Future<void> cerrarAnuncio(SupabaseClient cliente, int id) async {
    _anuncios = [
      for (final a in _anuncios)
        if (a.id != id) a,
    ];
    notifyListeners();
    try {
      await cliente.rpc<dynamic>('anuncio_cerrar', params: {'p_id': id});
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'eventos.cerrarAnuncio');
    }
  }

  /// Cobra el regalo de un aviso. Devuelve la respuesta del servidor
  /// ({ok, regalo, totales…}) o null si no hubo conexión.
  Future<Map<String, dynamic>?> cobrarRegalo(
    SupabaseClient cliente,
    int id,
  ) async {
    try {
      final r = await cliente.rpc<dynamic>(
        'anuncio_regalo',
        params: {'p_id': id},
      );
      return r is Map ? Map<String, dynamic>.from(r) : null;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'eventos.cobrarRegalo');
      return null;
    }
  }

  /// Ranking de una maratón: {primeros: [...], yo: {...}, premios: [...]}.
  static Future<Map<String, dynamic>> ranking(
    SupabaseClient cliente,
    int id,
  ) async {
    final r = await cliente.rpc<dynamic>(
      'evento_ranking',
      params: {'p_id': id},
    );
    return r is Map ? Map<String, dynamic>.from(r) : const {};
  }
}
