import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../errores/errores.dart';

/// Juegos con candado (servidor: juegos_estado / desbloquear_juego). Sin
/// conexión, o mientras no se sabe, todo se ve abierto: el servidor igual
/// no da premio en un juego con candado.
class JuegosDesbloqueo extends ChangeNotifier {
  JuegosDesbloqueo._();

  static final instancia = JuegosDesbloqueo._();

  Set<String>? _abiertos;
  int precio = 5;
  int partidas = 0;
  int partidasMin = 3;

  /// Talentos del regalo de bienvenida recién recibido (0 si no hubo).
  int regalo = 0;

  bool abierto(String juego) => _abiertos?.contains(juego) ?? true;

  Future<void> cargar(SupabaseClient cliente) async {
    try {
      final r = await cliente.rpc<dynamic>('juegos_estado');
      if (r is! Map) return;
      _abiertos = {
        for (final j in (r['iniciales'] as List? ?? const [])) '$j',
        for (final j in (r['desbloqueados'] as List? ?? const [])) '$j',
      };
      precio = (r['precio'] as num?)?.toInt() ?? precio;
      partidas = (r['partidas'] as num?)?.toInt() ?? partidas;
      partidasMin = (r['partidas_min'] as num?)?.toInt() ?? partidasMin;
      regalo = (r['regalo'] as num?)?.toInt() ?? 0;
      notifyListeners();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'desbloqueos.cargar');
    }
  }

  /// Desbloquea un juego. Devuelve la respuesta del servidor.
  Future<Map<String, dynamic>> desbloquear(
    SupabaseClient cliente,
    String juego,
  ) async {
    final r = await cliente.rpc<dynamic>(
      'desbloquear_juego',
      params: {'p_juego': juego},
    );
    final m = r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
    if (m['ok'] == true) await cargar(cliente);
    return m;
  }
}
