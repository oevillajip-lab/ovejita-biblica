import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/auth/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Escribir el código de 6 números que llegó por correo: para confirmar la
/// cuenta nueva o para cambiar la contraseña ([recovery]).
class EmailCodeScreen extends StatefulWidget {
  const EmailCodeScreen({
    super.key,
    required this.state,
    required this.email,
    this.recovery = false,
  });

  final AppState state;
  final String email;
  final bool recovery;

  @override
  State<EmailCodeScreen> createState() => _EmailCodeScreenState();
}

class _EmailCodeScreenState extends State<EmailCodeScreen> {
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _verified = false; // recuperación: código ya aceptado
  String? _message;
  int _wait = 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startWait();
  }

  void _startWait() {
    _wait = 60;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _wait--);
      if (_wait <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _code.text.replaceAll(RegExp(r'\D'), '');
    if (code.length < 6) {
      setState(
        () => _message = Interfaz.t(
          'auth.email_code_screen.escribe_el_codigo_completo_que_te',
          'Escribe el código completo que te llegó.',
        ),
      );
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await widget.state.auth.verifyEmailCode(
        email: widget.email,
        code: code,
        recovery: widget.recovery,
      );
      if (!mounted) return;
      if (widget.recovery) {
        setState(() => _verified = true);
      } else {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      setState(() => _message = friendlyAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _savePassword() async {
    if (_password.text.length < 8) {
      setState(
        () => _message = Interfaz.t(
          'auth.email_code_screen.usa_al_menos_8_caracteres',
          'Usa al menos 8 caracteres.',
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.state.auth.updatePassword(_password.text);
      if (!mounted) return;
      showGameToast(
        context,
        Interfaz.t(
          'auth.email_code_screen.listo_tu_contrasena_nueva_ya',
          '¡Listo! Tu contraseña nueva ya funciona.',
        ),
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      setState(() => _message = friendlyAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      if (widget.recovery) {
        await widget.state.auth.sendPasswordReset(widget.email);
      } else {
        await widget.state.auth.resendSignupCode(widget.email);
      }
      if (!mounted) return;
      showGameToast(
        context,
        Interfaz.t(
          'auth.email_code_screen.te_mandamos_un_codigo_nuevo',
          'Te mandamos un código nuevo.',
        ),
      );
      setState(_startWait);
    } catch (e) {
      setState(() => _message = friendlyAuthError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              GameTopBar(
                title: widget.recovery
                    ? Interfaz.t(
                        'auth.email_code_screen.nueva_contrasena',
                        'Nueva contraseña',
                      )
                    : Interfaz.t(
                        'auth.email_code_screen.confirma_tu_correo',
                        'Confirma tu correo',
                      ),
                showHome: false,
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: gameCardDecoration(playful),
                child: Column(
                  children: [
                    Text(
                      _verified
                          ? Interfaz.t(
                              'auth.email_code_screen.escribe_tu_contrasena_nueva',
                              'Escribe tu contraseña nueva.',
                            )
                          : Interfaz.f(
                              'auth.email_code_screen.te_mandamos_un_codigo_a_n',
                              'Te mandamos un código a\n{1}',
                              [widget.email],
                            ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Cada campo con su llave: al pasar del código a la
                    // contraseña se arma un campo nuevo y el teléfono abre el
                    // teclado completo (si no, quedaba el numérico).
                    if (!_verified)
                      TextField(
                        key: const ValueKey('codigo'),
                        controller: _code,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        maxLength: 8,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 34,
                          letterSpacing: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: '······',
                          filled: true,
                          fillColor: AppColors.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      )
                    else
                      TextField(
                        key: const ValueKey('contrasena'),
                        controller: _password,
                        autofocus: true,
                        obscureText: true,
                        keyboardType: TextInputType.visiblePassword,
                        autocorrect: false,
                        enableSuggestions: false,
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: InputDecoration(
                          labelText: Interfaz.t(
                            'auth.email_code_screen.contrasena_nueva',
                            'Contraseña nueva',
                          ),
                          helperText: Interfaz.t(
                            'auth.email_code_screen.al_menos_8_caracteres',
                            'Al menos 8 caracteres',
                          ),
                          filled: true,
                          fillColor: AppColors.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              AppButton(
                id: 'auth.email_code_screen.boton',
                label: _verified
                    ? Interfaz.t(
                        'auth.email_code_screen.guardar_contrasena',
                        'Guardar contraseña',
                      )
                    : Interfaz.t(
                        'auth.email_code_screen.confirmar',
                        'Confirmar',
                      ),
                color: PlayfulColors.green,
                busy: _busy,
                onPressed: _verified ? _savePassword : _verify,
              ),
              if (!_verified)
                BotonServidor(
                  id: 'auth.email_code_screen.boton_2',
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: TextoFondo.fuerte(context),
                    ),
                    onPressed: _wait > 0 || _busy ? null : _resend,
                    child: Text(
                      _wait > 0
                          ? Interfaz.f(
                              'auth.email_code_screen.reenviar_codigo_en_s',
                              'Reenviar código en {1} s',
                              [_wait],
                            )
                          : Interfaz.t(
                              'auth.email_code_screen.reenviar_codigo',
                              'Reenviar código',
                            ),
                    ),
                  ),
                ),
              if (_message != null) ...[
                const SizedBox(height: 12),
                Text(
                  _message!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (!_verified) ...[
                const SizedBox(height: 8),
                Text(
                  Interfaz.t(
                    'auth.email_code_screen.si_el_correo_trae_un_boton',
                    'Si el correo trae un botón o enlace en vez de código, tócalo y después vuelve aquí para iniciar sesión.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: TextoFondo.suave(context)),
                ),
                BotonServidor(
                  id: 'auth.email_code_screen.ya_confirme_iniciar_sesion',
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: TextoFondo.fuerte(context),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      Interfaz.t(
                        'auth.email_code_screen.ya_confirme_iniciar_sesion_2',
                        'Ya confirmé: iniciar sesión',
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                Interfaz.t(
                  'auth.email_code_screen.no_llego_revisa_la_carpeta_d',
                  '¿No llegó? Revisa la carpeta de spam o promociones.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(color: TextoFondo.suave(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
