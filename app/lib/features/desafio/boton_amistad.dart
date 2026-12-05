import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/errores/errores.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/push/push_service.dart';
import '../../core/servidor/mensajes_servidor.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/game_dialog.dart';

/// En el perfil de otro jugador: «Pedir amistad» si todavía no son amigos,
/// «Aceptar amistad» si él me la pidió, «Solicitud enviada» si ya la mandé.
/// Si ya son amigos, no aparece nada.
class BotonAmistad extends StatefulWidget {
  const BotonAmistad({super.key, required this.pid, required this.estado});

  final String pid;

  /// 'amigos', 'enviada', 'recibida' o null (del servidor).
  final String? estado;

  @override
  State<BotonAmistad> createState() => _BotonAmistadState();
}

class _BotonAmistadState extends State<BotonAmistad> {
  late String? _estado = widget.estado;
  bool _ocupado = false;

  Future<void> _tocar() async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    final client = AppScope.of(context).client;
    try {
      if (_estado == 'recibida') {
        await client.rpc<dynamic>(
          'respond_friend_request',
          params: {'p_from': widget.pid, 'p_accept': true},
        );
        unawaited(PushService.notify('friend_accepted', {'to': widget.pid}));
        if (mounted) setState(() => _estado = 'amigos');
      } else {
        final r = await client.rpc<dynamic>(
          'send_friend_request',
          params: {'p_to': widget.pid},
        );
        if (r is Map && r['ok'] == false) {
          if (mounted) {
            await showGameDialog(
              context,
              title: Interfaz.t(
                'desafio.boton_amistad.no_se_pudo',
                'No se pudo',
              ),
              message: MensajesServidor.de(
                '${r['reason']}',
                Interfaz.t(
                  'desafio.boton_amistad.no_se_pudo_enviar',
                  'No se pudo enviar la solicitud.',
                ),
              ),
            );
          }
        } else {
          unawaited(PushService.notify('friend_request', {'to': widget.pid}));
          if (mounted) setState(() => _estado = 'enviada');
        }
      }
    } on Object catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'boton_amistad.tocar');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_estado == 'amigos') return const SizedBox.shrink();
    final enviada = _estado == 'enviada';
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Center(
        child: SizedBox(
          width: 220,
          child: AppButton(
            id: 'desafio.boton_amistad.amistad',
            label: switch (_estado) {
              'recibida' => Interfaz.t(
                'desafio.boton_amistad.aceptar',
                'Aceptar amistad',
              ),
              'enviada' => Interfaz.t(
                'desafio.boton_amistad.enviada',
                'Solicitud enviada',
              ),
              _ => Interfaz.t('desafio.boton_amistad.pedir', 'Pedir amistad'),
            },
            color: PlayfulColors.blue,
            compact: true,
            busy: _ocupado,
            onPressed: enviada ? null : _tocar,
          ),
        ),
      ),
    );
  }
}
