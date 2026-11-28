import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/auth/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../mascot/mascot_avatar.dart';
import 'email_auth_screen.dart';

/// Primera pantalla: la ovejita saluda y se elige cómo entrar.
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
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(friendlyAuthError(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openEmail(EmailAuthMode mode) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => EmailAuthScreen(state: widget.state, mode: mode),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final defaultTone = widget.state.mainCharacter?.skinTones.values.elementAtOrNull(2) ?? '#C99A6E';

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: Column(
            children: [
              const Spacer(),
              MascotAvatar(skinColor: colorFromHex(defaultTone), size: 170),
              const SizedBox(height: 24),
              Text('¡Hola!', style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text(
                'Cuida a tu ovejita mientras recorres la Biblia.',
                textAlign: TextAlign.center,
                style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
              ),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: _busy ? null : _google,
                icon: const Text('G', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.gold)),
                label: const Text('Continuar con Google'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _busy ? null : () => _openEmail(EmailAuthMode.signUp),
                child: const Text('Crear cuenta con correo'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : () => _openEmail(EmailAuthMode.signIn),
                child: const Text('Ya tengo cuenta'),
              ),
              const SizedBox(height: 8),
              Text(
                'Si eres niño o niña, pide a un adulto que te ayude a crear la cuenta.',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
