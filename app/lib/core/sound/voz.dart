import 'package:flutter_tts/flutter_tts.dart';

import '../errores/errores.dart';

/// La ovejita lee en voz alta (voz del teléfono, sin audios grabados): para
/// los más chicos que todavía no leen.
class Voz {
  Voz._();

  static final instancia = Voz._();

  final _tts = FlutterTts();
  bool _lista = false;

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
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.preparar');
    }
  }

  /// Lee [texto] (corta lo que estaba leyendo).
  Future<void> leer(String texto) async {
    try {
      await _preparar();
      await _tts.stop();
      await _tts.speak(texto);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.leer');
    }
  }

  Future<void> callar() async {
    try {
      await _tts.stop();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.callar');
    }
  }
}
