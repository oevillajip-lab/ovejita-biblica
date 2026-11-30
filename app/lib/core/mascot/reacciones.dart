import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../resources/recursos.dart';
import 'mascot_mood.dart';

/// Cómo reacciona la ovejita a lo que pasa: la cara al terminar un juego
/// según cómo le fue, y las horas en que aparece dormida. Viene del servidor
/// (assets/characters/reacciones.json): se cambia sin compilar.
class Reacciones {
  Reacciones._();

  static Map<int, MascotMood> _porEstrellas = const {
    0: MascotMood.sad,
    1: MascotMood.sad,
    2: MascotMood.happy,
    3: MascotMood.surprised,
  };
  static int _dormirDesde = 21;
  static int _dormirHasta = 6;
  static MascotMood _despierta = MascotMood.surprised;
  static Future<void>? _cargando;

  /// Lee el archivo (una vez; si falla, se reintenta en la próxima llamada
  /// y mientras tanto valen las reacciones de siempre).
  static Future<void> load() => _cargando ??= _leer();

  static Future<void> _leer() async {
    try {
      usarDatos(
        jsonDecode(
          await Recursos.instance.texto('assets/characters/reacciones.json'),
        ) as Map<String, dynamic>,
      );
    } on Object catch (error) {
      debugPrint('Reacciones: no se pudieron leer ($error)');
      _cargando = null;
    }
  }

  static MascotMood? _cara(Object? nombre) {
    for (final m in MascotMood.values) {
      if (m.name == nombre) return m;
    }
    return null;
  }

  /// Usa estos datos (mismo formato que reacciones.json).
  @visibleForTesting
  static void usarDatos(Map<String, dynamic> d) {
    final e = d['por_estrellas'];
    if (e is Map) {
      _porEstrellas = {
        for (final x in e.entries) ?int.tryParse('${x.key}'): ?_cara(x.value),
      };
    }
    final dormir = d['dormir'];
    if (dormir is Map) {
      _dormirDesde = (dormir['desde'] as num?)?.toInt() ?? _dormirDesde;
      _dormirHasta = (dormir['hasta'] as num?)?.toInt() ?? _dormirHasta;
    }
    _despierta = _cara(d['despierta']) ?? _despierta;
  }

  /// Cara al terminar un juego con [estrellas] de 3 (0 = perdió).
  static MascotMood porEstrellas(int estrellas) {
    final n = estrellas.clamp(0, 3);
    return _porEstrellas[n] ?? (n == 0 ? MascotMood.sad : MascotMood.happy);
  }

  /// Si a esta hora la ovejita está dormida al entrar.
  static bool esHoraDeDormir(DateTime ahora) {
    final h = ahora.hour;
    return _dormirDesde <= _dormirHasta
        ? h >= _dormirDesde && h < _dormirHasta
        : h >= _dormirDesde || h < _dormirHasta;
  }

  /// Cara al despertarla.
  static MascotMood get despierta => _despierta;
}
