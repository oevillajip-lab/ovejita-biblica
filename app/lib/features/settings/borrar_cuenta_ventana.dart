import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/sound/sonidos.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/game_dialog.dart';
import '../mascot/mascot_avatar.dart';
import '../../core/interfaz/interfaz.dart';

/// Pregunta antes de borrar la cuenta, en dos pasos para que no pase por
/// error:
///
/// 1. La ovejita triste y todo lo que se pierde para siempre, con
///    «Continuar» apagado unos segundos (el tiempo de leerlo). Quedarse se
///    puede tocar enseguida.
/// 2. Ya leído, la última pregunta, corta y sin espera.
///
/// Devuelve true solo si se confirmaron los dos.
Future<bool> confirmarBorrarCuenta(BuildContext context) async {
  unawaited(Sonidos.instance.tocar('abrir'));
  final leido = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _BorrarCuenta(),
  );
  if (leido != true || !context.mounted) return false;
  return showGameDialog(
    context,
    title: Interfaz.t(
      'settings.borrar_cuenta_ventana.borras_tu_cuenta_para_siempre',
      '¿Borras tu cuenta para siempre?',
    ),
    message: Interfaz.t(
      'settings.borrar_cuenta_ventana.esto_no_se_puede_deshacer',
      'Esto no se puede deshacer.',
    ),
    confirmLabel: Interfaz.t(
      'settings.borrar_cuenta_ventana.si_borrar',
      'Sí, borrar',
    ),
    cancelLabel: Interfaz.t(
      'settings.borrar_cuenta_ventana.quedarme',
      'Quedarme',
    ),
    confirmColor: PlayfulColors.red,
  );
}

class _BorrarCuenta extends StatefulWidget {
  const _BorrarCuenta();

  @override
  State<_BorrarCuenta> createState() => _BorrarCuentaState();
}

class _BorrarCuentaState extends State<_BorrarCuenta> {
  /// Segundos de espera antes de poder borrar.
  static const _espera = 10;
  int _falta = _espera;
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    _reloj = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _falta--);
      if (_falta <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final app = AppScope.of(context);
    final mascot = app.mascot;
    final nombre =
        mascot?.name ??
        Interfaz.t('settings.borrar_cuenta_ventana.tu_ovejita', 'tu ovejita');
    final names = app.config.economy;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
        decoration: gameCardDecoration(playful),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MascotAvatar(
                characterId: mascot?.characterId ?? 'ovejita',
                mood: MascotMood.sad,
                accessories: mascot?.equippedAccessories ?? const {},
                size: 150,
              ),
              const SizedBox(height: 6),
              Text(
                Interfaz.t(
                  'settings.borrar_cuenta_ventana.seguro_que_quieres_borrar_tu',
                  '¿Seguro que quieres borrar tu cuenta?',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: playful ? AppColors.textPrimary : AppColors.gold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                Interfaz.f(
                  'settings.borrar_cuenta_ventana.se_va_a_despedir_para_siempre',
                  '{1} se va a despedir para siempre. También se borra:',
                  [nombre],
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  height: 1.35,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              for (final linea in [
                Interfaz.f(
                  'settings.borrar_cuenta_ventana.nivel_y_lamparas',
                  '{1}, nivel, {2}, {3} y lámparas',
                  [names.steps, names.food, names.coins],
                ),
                Interfaz.t(
                  'settings.borrar_cuenta_ventana.accesorios_album_mapa_y_misiones',
                  'Accesorios, álbum, mapa y misiones',
                ),
                Interfaz.t(
                  'settings.borrar_cuenta_ventana.amigos_perlas_liga_y_codigo_de',
                  'Amigos, perlas, liga y código de jugador',
                ),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• $linea',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                Interfaz.t(
                  'settings.borrar_cuenta_ventana.no_se_puede_recuperar',
                  'No se puede recuperar.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.error,
                ),
              ),
              const SizedBox(height: 16),
              AppButton(
                id: 'settings.borrar_cuenta_ventana.mejor_no_me_quedo',
                label: Interfaz.t(
                  'settings.borrar_cuenta_ventana.mejor_no_me_quedo_2',
                  'Mejor no, me quedo',
                ),
                color: PlayfulColors.green,
                onPressed: () => Navigator.of(context).pop(false),
              ),
              const SizedBox(height: 10),
              AppButton(
                id: 'settings.borrar_cuenta_ventana.boton',
                label: _falta > 0
                    ? Interfaz.f(
                        'settings.borrar_cuenta_ventana.continuar_espera',
                        'Continuar ({1})',
                        [_falta],
                      )
                    : Interfaz.t(
                        'settings.borrar_cuenta_ventana.continuar',
                        'Continuar',
                      ),
                color: PlayfulColors.red,
                compact: true,
                onPressed: _falta > 0
                    ? null
                    : () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
