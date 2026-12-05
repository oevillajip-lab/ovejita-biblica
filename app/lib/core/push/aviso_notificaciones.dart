import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../errores/errores.dart';
import '../servidor/mensajes_servidor.dart';
import '../ui/game_dialog.dart';
import 'push_service.dart';
import '../interfaz/interfaz.dart';

/// Si el teléfono no deja mostrar notificaciones, avisa (como mucho una vez
/// cada [_cadaDias] días) que así no se entera de desafíos ni amistades.
/// El texto viene del servidor.
class AvisoNotificaciones {
  AvisoNotificaciones._();

  static const _clave = 'aviso_notificaciones_ultimo';
  static const _cadaDias = 7;

  static Future<void> revisar(BuildContext context) async {
    if (PushService.permitidas.value != false) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final ultimo = DateTime.tryParse(prefs.getString(_clave) ?? '');
      if (ultimo != null &&
          DateTime.now().difference(ultimo).inDays < _cadaDias) {
        return;
      }
      await prefs.setString(_clave, DateTime.now().toIso8601String());
    } on Object catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'aviso_notificaciones.revisar');
      return;
    }
    if (!context.mounted) return;
    await showGameDialog(
      context,
      title: Interfaz.t(
        'push.aviso_notificaciones.notificaciones_apagadas',
        'Notificaciones apagadas',
      ),
      message: MensajesServidor.de(
        'texto_notificaciones_apagadas',
        Interfaz.t(
          'push.aviso_notificaciones.asi_no_te_enteras_cuando_te',
          'Así no te enteras cuando te desafían o te piden amistad. Actívalas en los ajustes del teléfono: Apps → Ovi → Notificaciones.',
        ),
      ),
    );
  }
}
