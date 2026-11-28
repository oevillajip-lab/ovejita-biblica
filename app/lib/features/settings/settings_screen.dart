import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/auth/auth_service.dart';
import '../../core/theme/app_colors.dart';

/// Ajustes de la cuenta: cerrar sesión y borrar la cuenta.
/// Borrar la cuenta desde la app es obligatorio para publicar en el App Store.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.state});

  final AppState state;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _busy = false;

  Future<void> _signOut() async {
    await widget.state.auth.signOut();
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Borrar tu cuenta?'),
        content: const Text(
          'Se borrarán tu ovejita, tus Pasos y todo tu progreso. Esto no se puede deshacer.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Borrar', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      await widget.state.auth.deleteAccount();
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(friendlyAuthError(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = widget.state.auth.currentUser?.email;
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (email != null) ...[
            Text('Cuenta', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(email, style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 32),
          ],
          OutlinedButton(onPressed: _busy ? null : _signOut, child: const Text('Cerrar sesión')),
          const SizedBox(height: 16),
          TextButton(
            onPressed: _busy ? null : _deleteAccount,
            child: const Text('Borrar mi cuenta', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }
}
