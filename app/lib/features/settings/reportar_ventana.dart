import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/errores/errores.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/sound/sonidos.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/update/update_service.dart';
import '../mascot/mascot_avatar.dart';

/// Reportar un problema sin salir del juego: la ovejita, un recuadro para
/// escribir y «Enviar». Llega directo al panel (`reportar_problema`), con
/// quién lo mandó, su código, su liga y la versión instalada.
Future<void> reportarProblema(BuildContext context) async {
  unawaited(Sonidos.instance.tocar('abrir'));
  final enviado = await showDialog<bool>(
    context: context,
    builder: (_) => const _Reportar(),
  );
  if (enviado != true || !context.mounted) return;
  showGameToast(
    context,
    Interfaz.t(
      'settings.reportar_ventana.gracias_ya_nos_llego',
      '¡Gracias! Ya nos llegó. Te contestamos en la campanita.',
    ),
  );
}

class _Reportar extends StatefulWidget {
  const _Reportar();

  @override
  State<_Reportar> createState() => _ReportarState();
}

class _ReportarState extends State<_Reportar> {
  final _control = TextEditingController();

  /// Lo mismo que controla el servidor (app_config.soporte); acá solo es
  /// para no dejar escribir de más.
  static const _largo = 500;

  bool _enviando = false;
  String? _aviso;

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    setState(() {
      _enviando = true;
      _aviso = null;
    });
    final app = AppScope.of(context);
    try {
      final version = await UpdateService.installedVersion();
      final r = await app.client.rpc<dynamic>(
        'reportar_problema',
        params: {'p_texto': _control.text, 'p_version': version},
      );
      final datos = r is Map
          ? Map<String, dynamic>.from(r)
          : const <String, dynamic>{};
      if (!mounted) return;
      if (datos['ok'] == true) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() => _aviso = _motivo('${datos['reason']}'));
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'reportar_ventana.enviar');
      final mensaje = _motivo('sin_conexion');
      if (mounted) setState(() => _aviso = mensaje);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  /// Lo que dice el servidor cuando no lo acepta, en palabras del juego.
  String _motivo(String razon) => switch (razon) {
    'muy_corto' => Interfaz.t(
      'settings.reportar_ventana.cuentanos_un_poco_mas',
      'Cuéntanos un poco más, así te podemos ayudar.',
    ),
    'muy_largo' => Interfaz.t(
      'settings.reportar_ventana.es_muy_largo',
      'Es muy largo. Escríbelo un poco más corto.',
    ),
    'muchos_hoy' => Interfaz.t(
      'settings.reportar_ventana.ya_mandaste_varios_hoy',
      'Ya mandaste varios hoy. Mañana puedes mandar otro.',
    ),
    _ => Interfaz.t(
      'settings.reportar_ventana.no_se_pudo_enviar',
      'No se pudo enviar. Revisa tu conexión y prueba otra vez.',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final mascot = AppScope.of(context).mascot;
    final aviso = _aviso;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
        decoration: gameCardDecoration(playful),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MascotAvatar(
                characterId: mascot?.characterId ?? 'ovejita',
                mood: MascotMood.thinking,
                accessories: mascot?.equippedAccessories ?? const {},
                size: 110,
              ),
              const SizedBox(height: 6),
              Text(
                Interfaz.t('settings.reportar_ventana.que_paso', '¿Qué pasó?'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: playful ? AppColors.textPrimary : AppColors.gold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                Interfaz.t(
                  'settings.reportar_ventana.cuentanos_que_fallo',
                  'Cuéntanos qué falló y dónde estabas.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _control,
                autofocus: true,
                minLines: 4,
                maxLines: 6,
                maxLength: _largo,
                textCapitalization: TextCapitalization.sentences,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  hintText: Interfaz.t(
                    'settings.reportar_ventana.escribe_aqui',
                    'Escribe aquí…',
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppColors.goldSoft),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppColors.gold, width: 1.5),
                  ),
                ),
              ),
              if (aviso != null) ...[
                const SizedBox(height: 4),
                Text(
                  aviso,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.error,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              AppButton(
                id: 'settings.reportar_ventana.enviar',
                label: Interfaz.t(
                  'settings.reportar_ventana.enviar_2',
                  'Enviar',
                ),
                color: PlayfulColors.green,
                busy: _enviando,
                onPressed: _enviando ? null : _enviar,
              ),
              const SizedBox(height: 8),
              AppButton(
                id: 'settings.reportar_ventana.cancelar',
                label: Interfaz.t(
                  'settings.reportar_ventana.cancelar_2',
                  'Cancelar',
                ),
                color: PlayfulColors.orange,
                compact: true,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
