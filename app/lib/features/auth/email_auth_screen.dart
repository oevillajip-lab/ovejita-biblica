import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_dialog.dart';

import 'email_code_screen.dart';

import '../../core/app_state.dart';
import '../../core/auth/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';

enum EmailAuthMode { signUp, signIn }

/// Crear cuenta o iniciar sesión con correo y contraseña.
class EmailAuthScreen extends StatefulWidget {
  const EmailAuthScreen({super.key, required this.state, required this.mode});

  final AppState state;
  final EmailAuthMode mode;

  @override
  State<EmailAuthScreen> createState() => _EmailAuthScreenState();
}

class _EmailAuthScreenState extends State<EmailAuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidePassword = true;
  String? _message;

  bool get _isSignUp => widget.mode == EmailAuthMode.signUp;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final auth = widget.state.auth;
    try {
      if (_isSignUp) {
        final result = await auth.signUpWithEmail(
          email: _email.text,
          password: _password.text,
        );
        if (result == SignUpResult.alreadyRegistered) {
          if (!mounted) return;
          // Mismo correo = misma cuenta: se le agrega contraseña a la que ya
          // existe (por ejemplo, la de Google) en lugar de crear otra.
          final join = await showGameDialog(
            context,
            title: Interfaz.t(
              'auth.email_auth_screen.ese_correo_ya_tiene_cuenta',
              'Ese correo ya tiene cuenta',
            ),
            message: Interfaz.f(
              'auth.email_auth_screen.ya_hay_una_cuenta_con_quizas',
              'Ya hay una cuenta con {1} (quizás entraste con Google). ¿Quieres unirla y crearle una contraseña? Es la misma cuenta, con tu misma ovejita y tu avance, y podrás entrar con Google o con correo y contraseña.',
              [_email.text.trim()],
            ),
            confirmLabel: Interfaz.t(
              'auth.email_auth_screen.unir_y_crear_contrasena',
              'Unir y crear contraseña',
            ),
            cancelLabel: Interfaz.t(
              'auth.email_auth_screen.ahora_no',
              'Ahora no',
            ),
          );
          if (join == true) await _forgotPassword();
          return;
        }
        if (result == SignUpResult.confirmationEmailSent) {
          if (!mounted) return;
          await Navigator.of(context).push(
            RutaServidor<void>(
              builder: (_) => EmailCodeScreen(
                state: widget.state,
                email: _email.text.trim(),
              ),
            ),
          );
          return;
        }
      } else {
        await auth.signInWithEmail(
          email: _email.text,
          password: _password.text,
        );
      }
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      setState(() => _message = friendlyAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(
        () => _message = Interfaz.t(
          'auth.email_auth_screen.escribe_tu_correo_arriba_y_vuelve',
          'Escribe tu correo arriba y vuelve a tocar "Olvidé mi contraseña".',
        ),
      );
      return;
    }
    try {
      await widget.state.auth.sendPasswordReset(email);
      if (!mounted) return;
      await Navigator.of(context).push(
        RutaServidor<void>(
          builder: (_) => EmailCodeScreen(
            state: widget.state,
            email: email,
            recovery: true,
          ),
        ),
      );
    } catch (e) {
      setState(() => _message = friendlyAuthError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                GameTopBar(
                  title: _isSignUp
                      ? Interfaz.t(
                          'auth.email_auth_screen.crear_cuenta',
                          'Crear cuenta',
                        )
                      : Interfaz.t(
                          'auth.email_auth_screen.iniciar_sesion',
                          'Iniciar sesión',
                        ),
                  showHome: false,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: _decoration(
                    Interfaz.t(
                      'auth.email_auth_screen.correo_electronico',
                      'Correo electrónico',
                    ),
                  ),
                  validator: (v) =>
                      (v == null || !v.contains('@') || !v.contains('.'))
                      ? Interfaz.t(
                          'auth.email_auth_screen.escribe_un_correo_valido',
                          'Escribe un correo válido',
                        )
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _password,
                  obscureText: _hidePassword,
                  keyboardType: TextInputType.visiblePassword,
                  autocorrect: false,
                  enableSuggestions: false,
                  autofillHints: [
                    _isSignUp
                        ? AutofillHints.newPassword
                        : AutofillHints.password,
                  ],
                  decoration:
                      _decoration(
                        Interfaz.t(
                          'auth.email_auth_screen.contrasena',
                          'Contraseña',
                        ),
                      ).copyWith(
                        helperText: _isSignUp
                            ? Interfaz.t(
                                'auth.email_auth_screen.al_menos_8_caracteres',
                                'Al menos 8 caracteres',
                              )
                            : null,
                        suffixIcon: BotonServidor(
                          id: 'auth.email_auth_screen.visibility_outlined',
                          child: IconButton(
                            icon: Icon(
                              _hidePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () =>
                                setState(() => _hidePassword = !_hidePassword),
                          ),
                        ),
                      ),
                  validator: (v) => (v == null || v.length < 8)
                      ? Interfaz.t(
                          'auth.email_auth_screen.usa_al_menos_8_caracteres',
                          'Usa al menos 8 caracteres',
                        )
                      : null,
                ),
                const SizedBox(height: 24),
                AppButton(
                  id: 'auth.email_auth_screen.boton',
                  label: _isSignUp
                      ? Interfaz.t(
                          'auth.email_auth_screen.crear_cuenta_2',
                          'Crear cuenta',
                        )
                      : Interfaz.t('auth.email_auth_screen.entrar', 'Entrar'),
                  color: PlayfulColors.green,
                  busy: _busy,
                  onPressed: _submit,
                ),
                if (!_isSignUp)
                  BotonServidor(
                    id: 'auth.email_auth_screen.olvide_mi_contrasena',
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: TextoFondo.fuerte(context),
                      ),
                      onPressed: _busy ? null : _forgotPassword,
                      child: Text(
                        Interfaz.t(
                          'auth.email_auth_screen.olvide_mi_contrasena_2',
                          'Olvidé mi contraseña',
                        ),
                      ),
                    ),
                  ),
                if (_message != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _message!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: TextoFondo.suave(context)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _decoration(String label) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: AppColors.surface,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: AppColors.goldSoft),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: AppColors.gold, width: 1.5),
    ),
  );
}
