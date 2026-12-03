import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../errores/errores.dart';

/// La ovejita lee en voz alta (voz del teléfono, sin audios grabados): para
/// los más chicos que todavía no leen.
///
/// Reglas: lee solo lo que se pidió, y se calla sola apenas se elige una
/// opción, cambia lo que hay en pantalla o se va a otra pantalla
/// ([VozAlNavegar]). Nunca sigue hablando de algo que ya no se ve.
class Voz {
  Voz._();

  static final instancia = Voz._();

  final _tts = FlutterTts();
  bool _lista = false;

  /// Quién está hablando ahora (el botón o la historia que lo pidió; null:
  /// nadie). Los botones lo miran para mostrar «parar».
  final hablando = ValueNotifier<Object?>(null);

  /// Las historias se narran solas (se apaga con el parlante tachado y queda
  /// guardado en el teléfono).
  final narrar = ValueNotifier<bool>(true);

  /// Cada lectura nueva o «callar» sube el turno: lo que quedaba de la
  /// anterior ya no se lee.
  int _turno = 0;

  static const _claveNarrar = 'voz_narrar';

  /// Android lee como mucho unos 4000 caracteres de una vez: lo largo (un
  /// capítulo) se lee en partes.
  static const _parte = 3000;

  Future<void> _preparar() async {
    if (_lista) return;
    _lista = true;
    try {
      final idiomas = await _tts.getLanguages;
      final lista = idiomas is List
          ? [for (final i in idiomas) '$i']
          : const <String>[];
      final idioma = [
        'es-419',
        'es-US',
        'es-ES',
        'es-MX',
      ].where(lista.contains).firstOrNull;
      await _tts.setLanguage(idioma ?? 'es-ES');
      await _tts.setSpeechRate(0.45);
      await _tts.setPitch(1.15);
      await _tts.awaitSpeakCompletion(true);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.preparar');
    }
  }

  /// Al abrir la app: si el jugador apagó la narración de las historias.
  Future<void> iniciar() async {
    try {
      final p = await SharedPreferences.getInstance();
      narrar.value = p.getBool(_claveNarrar) ?? true;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.iniciar');
    }
  }

  /// Prende o apaga la narración de las historias.
  Future<void> cambiarNarrar(bool si) async {
    narrar.value = si;
    if (!si) await callar();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_claveNarrar, si);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.narrar');
    }
  }

  /// Lee [texto] (corta lo que estaba leyendo). [duenio] es quién lo pide.
  /// Devuelve true si lo leyó entero (false si lo cortaron).
  Future<bool> leer(String texto, {Object? duenio}) async {
    final turno = ++_turno;
    hablando.value = duenio ?? texto;
    try {
      await _preparar();
      await _tts.stop();
      for (final parte in partes(texto)) {
        if (turno != _turno) return false;
        await _tts.speak(parte);
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.leer');
      return false;
    }
    if (turno != _turno) return false;
    hablando.value = null;
    return true;
  }

  /// Se calla ya (y no sigue con lo que quedaba).
  Future<void> callar() async {
    _turno++;
    hablando.value = null;
    try {
      await _tts.stop();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.callar');
    }
  }

  /// Si el que habla es [duenio], se calla (al desaparecer su botón).
  void callarSiEs(Object duenio) {
    if (hablando.value == duenio) unawaited(callar());
  }

  /// [texto] en partes que el teléfono puede leer de una vez, cortando en
  /// el final de una oración.
  static List<String> partes(String texto) {
    final limpio = texto.trim();
    if (limpio.length <= _parte) return limpio.isEmpty ? const [] : [limpio];
    final oraciones = limpio.split(RegExp(r'(?<=[.!?;:])\s+'));
    final partes = <String>[];
    final b = StringBuffer();
    for (final o in oraciones) {
      if (b.length + o.length + 1 > _parte && b.isNotEmpty) {
        partes.add(b.toString());
        b.clear();
      }
      // Una oración larguísima se corta igual (por palabras).
      var resto = o;
      while (resto.length > _parte) {
        final corte = resto.lastIndexOf(' ', _parte);
        final i = corte <= 0 ? _parte : corte;
        partes.add(resto.substring(0, i));
        resto = resto.substring(i).trimLeft();
      }
      if (b.isNotEmpty) b.write(' ');
      b.write(resto);
    }
    if (b.isNotEmpty) partes.add(b.toString());
    return partes;
  }
}

/// Se calla al ir a otra pantalla o volver (también al abrir una ventana).
class VozAlNavegar extends NavigatorObserver {
  void _callar() => unawaited(Voz.instancia.callar());

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _callar();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _callar();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _callar();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _callar();
}
