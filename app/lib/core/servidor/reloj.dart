import 'package:supabase_flutter/supabase_flutter.dart';

import '../errores/errores.dart';

/// Compara la hora del teléfono con la del servidor. Todo lo que cuenta
/// (partidas, lecturas, desafíos, topes del día) se mide con la hora del
/// servidor; esto solo avisa al jugador si su teléfono está mal.
class RelojServidor {
  RelojServidor._();

  /// true si la hora del teléfono está bien o si no hay conexión para
  /// saberlo (sin conexión no se bloquea).
  static Future<bool> horaCorrecta(SupabaseClient cliente) async {
    try {
      final antes = DateTime.now();
      final r = await cliente.rpc<dynamic>('hora_servidor');
      final despues = DateTime.now();
      if (r is! Map) return true;
      final servidor = DateTime.tryParse('${r['ahora']}');
      if (servidor == null) return true;
      final tolerancia = Duration(
        minutes: (r['tolerancia_min'] as num?)?.toInt() ?? 5,
      );
      // La mitad de lo que tardó la respuesta corrige la demora de la red.
      final medio = antes.add(despues.difference(antes) ~/ 2);
      return medio.difference(servidor).abs() <= tolerancia;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'reloj.horaCorrecta');
      return true;
    }
  }
}
