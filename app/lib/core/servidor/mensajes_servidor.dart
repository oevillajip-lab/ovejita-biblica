import 'package:supabase_flutter/supabase_flutter.dart';

import '../errores/errores.dart';

/// Textos de «no se puede» escritos en el servidor (tabla
/// mensajes_servidor). Cuando el servidor dice que no con un motivo, la app
/// muestra este texto; así un bloqueo nuevo se explica sin compilar.
class MensajesServidor {
  MensajesServidor._();

  static Map<String, String> _textos = const {};

  static Future<void> cargar(SupabaseClient cliente) async {
    try {
      final r = await cliente.rpc<dynamic>('mensajes_motivos');
      if (r is Map) {
        _textos = {for (final e in r.entries) '${e.key}': '${e.value}'};
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'mensajes_servidor.cargar');
    }
  }

  /// El texto del servidor para [motivo]; si no hay, [porDefecto].
  static String de(String? motivo, String porDefecto) =>
      _textos[motivo] ?? porDefecto;

  /// Solo el texto del servidor (null si no tiene uno para [motivo]).
  static String? textoDe(String? motivo) => _textos[motivo];
}
