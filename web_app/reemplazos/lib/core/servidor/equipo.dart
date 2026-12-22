// Versión web de app/lib/core/servidor/equipo.dart (ver web_app/LEEME.md).
import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../errores/errores.dart';

/// El equipo del jugador: en la web, el navegador y su sistema. Se anota en
/// el servidor una vez por apertura, igual que en el teléfono.
abstract final class Equipo {
  static bool _anotado = false;

  /// Lo que se manda al servidor.
  static Future<Map<String, Object?>> datos() async {
    final w = await DeviceInfoPlugin().webBrowserInfo;
    final version = (await PackageInfo.fromPlatform()).version;
    return {
      'p_marca': 'Web',
      'p_modelo': w.browserName.name,
      'p_sistema': 'Web ${w.platform ?? ''}'.trim(),
      'p_memoria_mb': w.deviceMemory == null ? null : w.deviceMemory! * 1024,
      'p_poca_memoria': false,
      'p_version': version,
    };
  }

  /// Anota el equipo (una vez por apertura, con sesión y conexión).
  static Future<void> anotar(SupabaseClient client) async {
    if (_anotado) return;
    try {
      await client.rpc<dynamic>('anotar_equipo', params: await datos());
      _anotado = true;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'equipo.anotar');
    }
  }
}
