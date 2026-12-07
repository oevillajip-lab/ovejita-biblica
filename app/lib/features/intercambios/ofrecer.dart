import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/app_scope.dart';
import '../../core/errores/errores.dart';
import '../../core/servidor/mensajes_servidor.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/player_avatar.dart';
import 'intercambios_datos.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// ¿Se puede ofrecer este objeto? (encendido en el servidor y con las copias
/// que pide la regla; el servidor lo vuelve a revisar).
bool puedeIntercambiar(BuildContext context, Accessory a) {
  final app = AppScope.of(context);
  final cfg = app.config.intercambios;
  if (cfg['activo'] != true) return false;
  // Solo lo comprado en la tienda o lo que era para todos desde el principio.
  // Lo ganado, los estantes, los tesoros y las medallas no se intercambian
  // (el servidor lo vuelve a revisar: _intercambiable).
  const nunca = {'estante', 'tesoro', 'medalla'};
  if (nunca.contains(a.slot)) return false;
  if (a.precio == null && a.zone != 0) return false;
  final secciones = cfg['secciones'];
  if (secciones is List &&
      secciones.isNotEmpty &&
      !secciones.contains(a.slot)) {
    return false;
  }
  final minimo = cfg['solo_repetidos'] == false ? 1 : 2;
  return (app.ownedAccessories[a.id] ?? 0) >= minimo;
}

/// Ofrecer [a] a un amigo: se elige a quién (los que ya lo tienen están
/// marcados, pero se les puede ofrecer igual) y si es a cambio o de regalo.
Future<void> ofrecerIntercambio(BuildContext context, Accessory a) async {
  final app = AppScope.of(context);
  final datos = IntercambiosDatos(app.client);
  List<({Jugador jugador, bool loTiene})> amigos;
  try {
    amigos = await datos.amigos(a.id);
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'intercambio.amigos');
    if (context.mounted) await mostrarAvisoConexion(context);
    return;
  }
  if (!context.mounted) return;
  if (amigos.isEmpty) {
    await showGameDialog(
      context,
      title: Interfaz.t('intercambios.ofrecer.intercambiar', 'Intercambiar'),
      message: Interfaz.t(
        'intercambios.ofrecer.todavia_no_tienes_amigos_con',
        'Todavía no tienes amigos con quienes intercambiar. Agrega amigos desde la pestaña Amigos.',
      ),
    );
    return;
  }
  final elegido = await showModalBottomSheet<({Jugador jugador, bool loTiene})>(
    context: context,
    backgroundColor: Colors.white,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              Interfaz.f(
                'intercambios.ofrecer.a_quien_le_ofreces',
                '¿A quién le ofreces {1}?',
                [a.name],
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          for (final x in amigos)
            ListTile(
              leading: PlayerAvatar(
                characterId: x.jugador.personaje,
                colorId: x.jugador.color,
                size: 42,
              ),
              title: Text(x.jugador.nombre),
              subtitle: x.loTiene
                  ? Text(
                      Interfaz.t(
                        'intercambios.ofrecer.ya_lo_tiene',
                        'Ya lo tiene',
                      ),
                    )
                  : null,
              onTap: () => Navigator.of(ctx).pop(x),
            ),
        ],
      ),
    ),
  );
  if (elegido == null || !context.mounted) return;
  if (elegido.loTiene) {
    final igual = await showGameDialog(
      context,
      title: Interfaz.f(
        'intercambios.ofrecer.ya_lo_tiene_2',
        '{1} ya lo tiene',
        [elegido.jugador.nombre],
      ),
      message: Interfaz.t(
        'intercambios.ofrecer.quieres_ofrecerselo_igual',
        '¿Quieres ofrecérselo igual?',
      ),
      confirmLabel: Interfaz.t(
        'intercambios.ofrecer.ofrecer_igual',
        'Ofrecer igual',
      ),
      cancelLabel: Interfaz.t('intercambios.ofrecer.no', 'No'),
    );
    if (!igual || !context.mounted) return;
  }
  var regalo = false;
  if (app.config.intercambios['regalar'] != false) {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          Interfaz.f(
            'intercambios.ofrecer.como_se_lo_das_a',
            '¿Cómo se lo das a {1}?',
            [elegido.jugador.nombre],
          ),
        ),
        content: SizedBox(height: 90, child: GameImage(a.icono)),
        actions: [
          BotonServidor(
            id: 'intercambios.ofrecer.regalarlo',
            child: TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                Interfaz.t('intercambios.ofrecer.regalarlo_2', 'Regalarlo'),
              ),
            ),
          ),
          BotonServidor(
            id: 'intercambios.ofrecer.pedir_algo_a_cambio',
            child: TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                Interfaz.t(
                  'intercambios.ofrecer.pedir_algo_a_cambio_2',
                  'Pedir algo a cambio',
                ),
              ),
            ),
          ),
        ],
      ),
    );
    if (r == null || !context.mounted) return;
    regalo = r;
  }
  Map<String, dynamic> res;
  try {
    res = await datos.ofrecer(elegido.jugador.id, a.id, regalo: regalo);
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'intercambio.ofrecer');
    if (context.mounted) await mostrarAvisoConexion(context);
    return;
  }
  if (!context.mounted) return;
  if (res['ok'] == true) {
    showGameToast(
      context,
      regalo
          ? Interfaz.f(
              'intercambios.ofrecer.listo_vera_tu_regalo',
              '¡Listo! {1} verá tu regalo.',
              [elegido.jugador.nombre],
            )
          : Interfaz.f(
              'intercambios.ofrecer.listo_vera_tu_oferta_y_te',
              '¡Listo! {1} verá tu oferta y te responderá.',
              [elegido.jugador.nombre],
            ),
    );
  } else {
    unawaited(
      showGameDialog(
        context,
        title: Interfaz.t(
          'intercambios.ofrecer.no_se_pudo_ofrecer',
          'No se pudo ofrecer',
        ),
        message: MensajesServidor.de(
          res['reason'] as String?,
          Interfaz.t(
            'intercambios.ofrecer.intenta_de_nuevo_en_un_rato',
            'Intenta de nuevo en un rato.',
          ),
        ),
      ),
    );
  }
}
