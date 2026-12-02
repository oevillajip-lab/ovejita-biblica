import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../errores/errores.dart';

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
  });

  final int id;
  final String titulo;
  final String texto;
  final String? imagen;

  /// Guía por pasos que abre este aviso (guias.json, sección «guias»).
  final String? guia;

  /// La guía sale sola al entrar (una vez).
  final bool abrir;

  factory Anuncio.desdeJson(Map<String, dynamic> j) => Anuncio(
    id: (j['id'] as num).toInt(),
    titulo: (j['titulo'] as String?) ?? '',
    texto: (j['texto'] as String?) ?? '',
    imagen: j['imagen'] as String?,
    guia: j['guia'] as String?,
    abrir: j['abrir'] == true,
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
  List<Anuncio> get anuncios => _anuncios;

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
