import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_dialog.dart';

import '../../core/app_state.dart';
import '../../core/auth/auth_service.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/nav_buttons.dart';
import '../mascot/mascot_avatar.dart';
import 'email_auth_screen.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';

/// Elegir cómo entrar (después de tocar JUGAR sin sesión iniciada).
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.state});

  final AppState state;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _busy = false;

  Future<void> _google() async {
    setState(() => _busy = true);
    try {
      await widget.state.auth.signInWithGoogle();
    } catch (e) {
      if (mounted) {
        showGameToast(context, friendlyAuthError(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openEmail(EmailAuthMode mode) {
    Navigator.of(context).push(
      RutaServidor<void>(
        builder: (_) => EmailAuthScreen(state: widget.state, mode: mode),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight - 32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: RoundIconButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: Interfaz.t(
                          'auth.welcome_screen.volver_a_la_portada',
                          'Volver a la portada',
                        ),
                        color: PlayfulColors.orange,
                        onPressed: widget.state.backToCover,
                      ),
                    ),
                    Image.asset(
                      'assets/branding/logo.png',
                      height: box.maxHeight * 0.16,
                      fit: BoxFit.contain,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        MascotAvatar(
                          characterId: 'ovejito',
                          mood: MascotMood.greeting,
                          size: box.maxWidth * 0.36,
                        ),
                        MascotAvatar(
                          characterId: 'ovejita',
                          mood: MascotMood.happy,
                          size: box.maxWidth * 0.36,
                        ),
                      ],
                    ),
                    Text(
                      Interfaz.t(
                        'auth.welcome_screen.cuida_a_tu_ovejita_mientras',
                        'Cuida a tu ovejita mientras recorres la Biblia.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: playful ? Colors.white : AppColors.textSecondary,
                        shadows: playful
                            ? const [
                                Shadow(
                                  color: PlayfulColors.outline,
                                  offset: Offset(0, 1.5),
                                  blurRadius: 2,
                                ),
                              ]
                            : null,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppButton(
                          id: 'auth.welcome_screen.continuar_con_google',
                          label: Interfaz.t(
                            'auth.welcome_screen.continuar_con_google_2',
                            'Continuar con Google',
                          ),
                          color: PlayfulColors.yellow,
                          icon: const Text(
                            'G',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          busy: _busy,
                          onPressed: _google,
                        ),
                        const SizedBox(height: 12),
                        AppButton(
                          id: 'auth.welcome_screen.crear_cuenta_con_correo',
                          label: Interfaz.t(
                            'auth.welcome_screen.crear_cuenta_con_correo_2',
                            'Crear cuenta con correo',
                          ),
                          color: PlayfulColors.blue,
                          onPressed: _busy
                              ? null
                              : () => _openEmail(EmailAuthMode.signUp),
                        ),
                        const SizedBox(height: 4),
                        BotonServidor(
                          id: 'auth.welcome_screen.ya_tengo_cuenta',
                          child: TextButton(
                            onPressed: _busy
                                ? null
                                : () => _openEmail(EmailAuthMode.signIn),
                            child: Text(
                              Interfaz.t(
                                'auth.welcome_screen.ya_tengo_cuenta_2',
                                'Ya tengo cuenta',
                              ),
                              style: TextStyle(
                                fontSize: 17,
                                color: playful
                                    ? TextoFondo.fuerte(context)
                                    : AppColors.gold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      Interfaz.t(
                        'auth.welcome_screen.si_eres_nino_o_nina_pide_a_u',
                        'Si eres niño o niña, pide a un adulto que te ayude a crear la cuenta.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: playful
                            ? TextoFondo.fuerte(context)
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
