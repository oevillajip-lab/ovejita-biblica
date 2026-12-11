import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../errores/errores.dart';

/// El teléfono del jugador (marca, modelo, sistema, memoria): se anota en el
/// servidor una vez por apertura. Con eso, el informe de rendimiento de los
/// juegos (cuadros por segundo de cada partida) dice en qué teléfono anduvo
/// lento, y llega un correo al administrador (ver supabase/functions/
/// avisar-rendimiento).
abstract final class Equipo {
  static bool _anotado = false;

  /// Lo que se manda al servidor.
  static Future<Map<String, Object?>> datos() async {
    final info = DeviceInfoPlugin();
    final version = (await PackageInfo.fromPlatform()).version;
    if (Platform.isAndroid) {
      final a = await info.androidInfo;
      return {
        'p_marca': a.manufacturer,
        'p_modelo': a.model,
        'p_sistema': 'Android ${a.version.release} (API ${a.version.sdkInt})',
        'p_memoria_mb': a.physicalRamSize,
        'p_poca_memoria': a.isLowRamDevice,
        'p_version': version,
      };
    }
    if (Platform.isIOS) {
      final i = await info.iosInfo;
      return {
        'p_marca': 'Apple',
        'p_modelo': i.modelName,
        'p_sistema': 'iOS ${i.systemVersion}',
        'p_memoria_mb': null,
        'p_poca_memoria': false,
        'p_version': version,
      };
    }
    return {
      'p_marca': Platform.operatingSystem,
      'p_modelo': Platform.operatingSystem,
      'p_sistema': Platform.operatingSystemVersion,
      'p_memoria_mb': null,
      'p_poca_memoria': false,
      'p_version': version,
    };
  }

  /// Anota el teléfono (una vez por apertura, con sesión y conexión).
  static Future<void> anotar(SupabaseClient client) async {
    if (_anotado) return;
    try {
      await client.rpc<dynamic>('anotar_equipo', params: await datos());
      _anotado = true;
    } catch (fallo, pila) {
      // Sin conexión se vuelve a probar en la próxima apertura con señal.
      Errores.anotar(fallo, pila, 'equipo.anotar');
    }
  }
}
