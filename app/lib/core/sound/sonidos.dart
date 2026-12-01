import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../resources/recursos.dart';

/// Ajustes de un sonido (de sonidos.json).
class AjusteSonido {
  const AjusteSonido({
    required this.archivo,
    this.volumen = 1,
    this.desde = 0,
    this.hasta,
    this.velocidad = 1,
    this.activo = true,
  });

  factory AjusteSonido.desdeJson(Map<String, dynamic> j) => AjusteSonido(
    archivo: j['archivo'] as String,
    volumen: ((j['volumen'] as num?)?.toDouble() ?? 1).clamp(0, 1),
    desde: ((j['desde'] as num?)?.toDouble() ?? 0).clamp(0, 600),
    hasta: (j['hasta'] as num?)?.toDouble(),
    velocidad: ((j['velocidad'] as num?)?.toDouble() ?? 1).clamp(0.25, 4),
    activo: j['activo'] as bool? ?? true,
  );

  final String archivo;
  final double volumen;
  final double desde;
  final double? hasta;
  final double velocidad;
  final bool activo;
}

/// Sonidos del juego. Vienen instalados (assets/sonidos/) y el servidor
/// puede cambiarlos sin compilar: contenido/recursos/assets/sonidos/ trae
/// sonidos.json (qué archivo, volumen, recorte, velocidad, encendido) y los
/// archivos nuevos, que se descargan solos. Respeta el ajuste "Sonidos".
class Sonidos {
  Sonidos._();

  static final instance = Sonidos._();

  /// Si el jugador tiene los sonidos encendidos (lo da Ajustes).
  bool Function() encendidos = () => true;

  Map<String, AjusteSonido> _eventos = const {};
  Future<void>? _cargando;
  final _reproductores = <AudioPlayer>[];
  var _siguiente = 0;
  static const _simultaneos = 4;

  /// Los sonidos se mezclan con la música: no piden el audio del teléfono
  /// para ellos solos. Si lo pidieran, Android pausaría la música de fondo
  /// con cada toque de botón.
  static final _mezclado = AudioContext(
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
    iOS: AudioContextIOS(options: const {AVAudioSessionOptions.mixWithOthers}),
  );

  /// Lee sonidos.json (el del servidor si hay, si no el que trae el juego).
  Future<void> cargar() => _cargando ??= _leer();

  Future<void> _leer() async {
    try {
      final d = jsonDecode(
        await Recursos.instance.texto('assets/sonidos/sonidos.json'),
      ) as Map<String, dynamic>;
      _eventos = {
        for (final e in (d['eventos'] as Map<String, dynamic>).entries)
          e.key: AjusteSonido.desdeJson(
            Map<String, dynamic>.from(e.value as Map),
          ),
      };
    } on Object catch (error) {
      // Sin la lista el juego sigue, en silencio; se reintenta la próxima.
      debugPrint('Sonidos: no se pudo leer la lista ($error)');
      _cargando = null;
    }
  }

  Future<AudioPlayer> _reproductor() async {
    if (_reproductores.length < _simultaneos) {
      final p = AudioPlayer();
      _reproductores.add(p);
      await p.setAudioContext(_mezclado);
      await p.setReleaseMode(ReleaseMode.stop);
      return p;
    }
    return _reproductores[_siguiente++ % _reproductores.length];
  }

  /// Toca el sonido de un evento ('toque', 'ganar', 'lampara'...).
  Future<void> tocar(String evento) async {
    if (!encendidos()) return;
    if (_eventos.isEmpty) await cargar();
    final a = _eventos[evento];
    if (a == null || !a.activo || a.volumen <= 0) return;
    final clave = 'assets/sonidos/${a.archivo}';
    try {
      final Source fuente;
      final r = Recursos.instance;
      if (r.esRemoto(clave)) {
        // Cambiado desde el servidor: el archivo descargado. Si todavía no
        // se bajó, se usa el que trae el juego con ese nombre (si hay).
        final f = await r.obtener(clave);
        fuente = f != null
            ? DeviceFileSource(f.path)
            : AssetSource(clave.substring(7));
      } else {
        fuente = AssetSource(clave.substring(7));
      }
      final p = await _reproductor();
      await p.stop();
      await p.setVolume(a.volumen);
      await p.setPlaybackRate(a.velocidad);
      await p.setSource(fuente);
      if (a.desde > 0) {
        await p.seek(Duration(milliseconds: (a.desde * 1000).round()));
      }
      await p.resume();
      final hasta = a.hasta;
      if (hasta != null && hasta > a.desde) {
        final dura = (hasta - a.desde) / a.velocidad;
        unawaited(
          Future<void>.delayed(
            Duration(milliseconds: (dura * 1000).round()),
            p.stop,
          ),
        );
      }
    } on Object catch (error) {
      debugPrint('Sonidos: no se pudo tocar "$evento" ($error)');
    }
  }

  /// Sonido del final de un juego según las estrellas (0 = perdió).
  Future<void> resultado(int estrellas) => tocar(
    estrellas <= 1
        ? 'perder'
        : estrellas >= 3
        ? 'perfecto'
        : 'ganar',
  );
}
