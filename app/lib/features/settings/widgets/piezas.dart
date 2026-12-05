// Ajustes: título de sección, interruptores y actualizaciones.
part of '../settings_screen.dart';

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
    child: Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.w700,
        color: AppColors.textSecondary,
      ),
    ),
  );
}

/// Fila que abre otra pantalla.
class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    secondary: Icon(icon, color: AppColors.gold),
    title: Text(title),
    subtitle: Text(subtitle),
    value: value,
    activeThumbColor: AppColors.gold,
    onChanged: onChanged,
  );
}

/// Versión instalada y botón para buscar una nueva.
class _UpdatesTile extends StatefulWidget {
  const _UpdatesTile();

  @override
  State<_UpdatesTile> createState() => _UpdatesTileState();
}

class _UpdatesTileState extends State<_UpdatesTile> {
  bool _checking = false;

  Future<void> _check() async {
    setState(() => _checking = true);
    AppRelease? release;
    String? error;
    try {
      release = await UpdateService(AppScope.of(context).client).check();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'settings_screen.check');
      error = Interfaz.t(
        'settings.piezas.no_hay_conexion_intenta_de_nuevo',
        'No hay conexión. Intenta de nuevo.',
      );
    }
    if (!mounted) return;
    setState(() => _checking = false);
    if (release != null) {
      await showUpdateDialog(context, release);
      return;
    }
    showGameToast(
      context,
      error ??
          Interfaz.t(
            'settings.piezas.tienes_la_ultima_version',
            'Tienes la última versión.',
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(Icons.system_update_rounded, color: AppColors.gold),
      title: Text(
        Interfaz.t(
          'settings.piezas.buscar_actualizacion',
          'Buscar actualización',
        ),
      ),
      subtitle: FutureBuilder<String>(
        future: UpdateService.installedVersion(),
        builder: (context, snap) => Text(
          Interfaz.f(
            'settings.piezas.version_instalada',
            'Versión instalada: {1}',
            [snap.data ?? AppInfo.version],
          ),
        ),
      ),
      trailing: _checking
          ? const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          : const Icon(Icons.chevron_right_rounded),
      onTap: _checking ? null : _check,
    );
  }
}
