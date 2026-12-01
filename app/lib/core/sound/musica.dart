import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';

import '../resources/recursos.dart';

/// Música del juego. Viene instalada (assets/musica/) y el servidor puede
/// cambiarla sin compilar (sección "musica" de sonidos.json y archivos en
/// contenido/recursos/assets/musica/).
///
/// Suena siempre una lista: la de fondo (niños o adultos) en todo el juego,
/// y al entrar a un juego o a una historia, la que corresponde; al salir
/// vuelve la de fondo. Respeta el ajuste "Música" y se pausa cuando el
/// juego queda en segundo plano.
class Musica {
  Musica._();

  static final instance = Musica._();

  /// Si el jugador tiene la música encendida (lo da Ajustes).
  bool Function() encendida = () => true;

  final _p = AudioPlayer();

  /// La música sí pide el audio del teléfono (así se pausa con una llamada
  /// u otra app), pero en iOS deja sonar a la vez los sonidos del juego.
  static final _contexto = AudioContext(
    android: const AudioContextAndroid(usageType: AndroidUsageType.game),
    iOS: AudioContextIOS(options: const {AVAudioSessionOptions.mixWithOthers}),
  );
  bool _contextoListo = false;
  Map<String, List<String>> _listas = const {};
  Map<String, String> _porJuego = const {};
  double _volumen = 0.45;
  Future<void>? _cargando;
  AppLifecycleListener? _vida;

  bool _ninos = false;
  String? _sonando;
  int _pista = 0;
  bool _enPausa = false;

  /// Lista que debería sonar ahora (la de fondo si no hay otra).
  String? _pedida;
  StreamSubscription<void>? _fin;

  String get _fondo => _ninos ? 'fondo_ninos' : 'fondo_adultos';

  Future<void> cargar() => _cargando ??= _leer();

  Future<void> _leer() async {
    try {
      final d = jsonDecode(
        await Recursos.instance.texto('assets/sonidos/sonidos.json'),
      ) as Map<String, dynamic>;
      final m = Map<String, dynamic>.from(d['musica'] as Map? ?? const {});
      _volumen = ((m['volumen'] as num?)?.toDouble() ?? 0.45).clamp(0, 1);
      _listas = {
        for (final e in (m['listas'] as Map? ?? const {}).entries)
          '${e.key}': [for (final a in e.value as List) '$a'],
      };
      _porJuego = {
        for (final e in (m['por_juego'] as Map? ?? const {}).entries)
          '${e.key}': '${e.value}',
      };
    } on Object catch (error) {
      // Sin la lista el juego sigue, sin música; se reintenta la próxima.
      debugPrint('Música: no se pudo leer la lista ($error)');
      _cargando = null;
    }
    _vida ??= AppLifecycleListener(
      onHide: () => unawaited(_pausar()),
      onShow: () => unawaited(_seguir()),
    );
    _fin ??= _p.onPlayerComplete.listen((_) => unawaited(_siguiente()));
  }

  /// Fondo de niños (hasta 11 años) o de jóvenes y adultos.
  Future<void> fondo({required bool ninos}) async {
    _ninos = ninos;
    if (_pedida == null || _pedida!.startsWith('fondo_')) {
      await _poner(_fondo);
    }
  }

  /// Entra a un juego ('honda', 'laberinto'...) o a 'historia'.
  Future<void> entrar(String juego) async {
    await cargar();
    final lista = _porJuego[juego] ?? _porJuego['_otros'] ?? 'fondo';
    await _poner(lista == 'fondo' ? _fondo : lista);
  }

  /// Vuelve a la música de fondo.
  Future<void> volverAlFondo() => _poner(_fondo);

  bool? _ultimoAjuste;

  /// Se prendió o apagó la música en Ajustes (se llama ante cualquier
  /// cambio de ajustes: solo hace algo si cambió la música).
  Future<void> ajusteCambiado() async {
    final ahora = encendida();
    if (_ultimoAjuste == ahora) return;
    _ultimoAjuste = ahora;
    if (ahora) {
      final pedida = _pedida;
      _sonando = null;
      if (pedida != null) await _poner(pedida);
    } else {
      await _p.stop();
      _sonando = null;
    }
  }

  Future<void> _poner(String lista) async {
    _pedida = lista;
    // Punto de partida del ajuste: si no, el primer cambio de cualquier
    // ajuste (por ejemplo, guardar la edad) reiniciaba la canción.
    _ultimoAjuste ??= encendida();
    if (!encendida() || _enPausa) return;
    await cargar();
    if (_sonando == lista) return;
    _sonando = lista;
    _pista = 0;
    await _tocarPista();
  }

  Future<void> _tocarPista() async {
    final lista = _sonando;
    final pistas = lista == null ? null : _listas[lista];
    if (pistas == null || pistas.isEmpty) {
      await _p.stop();
      return;
    }
    final clave = 'assets/musica/${pistas[_pista % pistas.length]}';
    try {
      final r = Recursos.instance;
      final Source fuente;
      if (r.esRemoto(clave)) {
        // Cambiada desde el servidor: el archivo descargado (si todavía no
        // se bajó, la que trae el juego con ese nombre).
        final f = await r.obtener(clave);
        fuente = f != null
            ? DeviceFileSource(f.path)
            : AssetSource(clave.substring(7));
      } else {
        fuente = AssetSource(clave.substring(7));
      }
      // Una sola pista: se repite sola; varias: van en orden.
      if (!_contextoListo) {
        await _p.setAudioContext(_contexto);
        _contextoListo = true;
      }
      await _p.setReleaseMode(
        pistas.length == 1 ? ReleaseMode.loop : ReleaseMode.stop,
      );
      await _p.setVolume(_volumen);
      await _p.play(fuente);
    } on Object catch (error) {
      debugPrint('Música: no se pudo tocar "$clave" ($error)');
    }
  }

  Future<void> _siguiente() async {
    final pistas = _listas[_sonando];
    if (pistas == null || pistas.length < 2) return;
    _pista++;
    await _tocarPista();
  }

  Future<void> _pausar() async {
    _enPausa = true;
    await _p.pause();
  }

  Future<void> _seguir() async {
    _enPausa = false;
    if (!encendida()) return;
    if (_sonando != null && _sonando == _pedida) {
      await _p.resume();
    } else if (_pedida != null) {
      await _poner(_pedida!);
    }
  }
}
