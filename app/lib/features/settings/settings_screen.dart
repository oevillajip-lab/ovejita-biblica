import '../../core/guias/boton_ayuda.dart';
import '../../core/guias/ayuda_al_entrar.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_dialog.dart';

import '../../core/update/update_service.dart';
import '../update/update_dialog.dart';

import '../../core/app_scope.dart';
import '../../core/app_state.dart';
import '../../core/auth/auth_service.dart';
import '../../core/config/app_info.dart';
import '../../core/profile/age_group.dart';
import '../../core/profile/parental_control_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/pin_field.dart';
import '../../core/ui/player_avatar.dart';
import '../profile/profile_screen.dart';
import 'borrar_cuenta_ventana.dart';
import 'widgets/sobre_el_juego.dart';
import 'padres_screen.dart';
import '../../core/errores/errores.dart';
import '../../core/guias/guias.dart';
import '../mascot/lista_con_ovejita.dart';
import '../../core/theme/temas.dart';
import '../temas/temas_screen.dart';

/// Ajustes: rango de edad (protegido con PIN de adulto), PIN, cerrar sesión
/// y borrar la cuenta (obligatorio para publicar en el App Store).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.state});

  final AppState state;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _busy = false;
  bool? _hasPin;

  ParentalControlService get _parental => widget.state.parental;

  @override
  void initState() {
    super.initState();
    _loadPin();
  }

  Future<void> _loadPin() async {
    try {
      final has = await _parental.hasPin();
      if (mounted) setState(() => _hasPin = has);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'settings_screen.loadPin');
      if (mounted) setState(() => _hasPin = null);
    }
  }

  void _toast(String message) => showGameToast(context, message);

  Future<void> _changeAge() async {
    final current = widget.state.ageGroup;
    final chosen = await showModalBottomSheet<AgeGroup>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                '¿Quién va a jugar?',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Hay dos partidas: niños (3 a 11 años) y mayores (desde 12). '
                'Cada una guarda sus puntos, su mapa, sus misiones y lo que '
                'leíste, y nunca se borra. Tu ovejita y su ropa siguen igual.',
                textAlign: TextAlign.center,
              ),
            ),
            for (final g in AgeGroup.values)
              ListTile(
                title: Text(g.label),
                trailing: g == current
                    ? Icon(Icons.check, color: AppColors.gold)
                    : null,
                onTap: () => Navigator.pop(context, g),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (chosen == null || chosen == current || !mounted) return;

    String? pin;
    if (_hasPin ?? true) {
      pin = await askParentalPin(
        context,
        message: 'Para cambiar la edad, un adulto tiene que escribir el PIN.',
      );
      if (pin == null || !mounted) return;
    }

    setState(() => _busy = true);
    try {
      final result = await _parental.changeAgeGroup(chosen, pin: pin);
      if (!result.ok) {
        _toast(result.message);
        return;
      }
      await widget.state.reloadProfile();
      final sameSave = chosen.saveSlot == current.saveSlot;
      _toast(
        sameSave
            ? 'Listo: ahora el juego está pensado para "${chosen.label}".'
            : 'Listo: ahora juegas en la partida de "${chosen.label}".',
      );
    } catch (e) {
      _toast(friendlyAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createOrResetPin({required bool reset}) async {
    final pin = TextEditingController();
    final repeat = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(reset ? 'Crear un PIN nuevo' : 'Crear PIN de adulto'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (reset)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Solo funciona si iniciaste sesión hace menos de 10 minutos.',
                ),
              ),
            PinField(controller: pin, label: 'PIN', autofocus: true),
            const SizedBox(height: 12),
            PinField(controller: repeat, label: 'Repetir PIN'),
          ],
        ),
        actions: [
          const BotonAyuda(clave: 'ajustes'),

          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              if (pin.text.length == 4 && pin.text == repeat.text) {
                Navigator.pop(context, pin.text);
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (value == null) return;
    setState(() => _busy = true);
    try {
      final result = reset
          ? await _parental.resetPin(value)
          : await _parental.createPin(value);
      _toast(result.ok ? 'PIN guardado.' : result.message);
      await _loadPin();
    } catch (e) {
      _toast(friendlyAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Prende o apaga los avisos de mensajes (los manda el servidor). Si no
  /// hay conexión, queda como estaba y se avisa.
  Future<void> _setAvisosMensajes(bool activo) async {
    final p = widget.state.preferences;
    await p.setAvisosMensajes(activo);
    try {
      await widget.state.client.rpc<dynamic>(
        'avisos_mensajes',
        params: {'p_activo': activo},
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'settings_screen.setAvisosMensajes');
      await p.setAvisosMensajes(!activo);
      _toast('No se pudo cambiar. Revisa tu conexión.');
    }
  }

  Future<void> _reiniciarAyudas() async {
    final usuario = widget.state.auth.currentUser?.id;
    if (usuario == null) return;
    await Guias.reiniciar(usuario);
    _toast('Listo: las ayudas vuelven a salir.');
  }

  Future<void> _signOut() async {
    // Primero se manda lo jugado sin conexión: al salir se borra del
    // teléfono todo lo de esta cuenta.
    setState(() => _busy = true);
    final faltan = await widget.state.enviarAntesDeSalir();
    if (!mounted) return;
    setState(() => _busy = false);
    if (faltan > 0) {
      final salir = await showGameDialog(
        context,
        title: 'Tienes partidas sin enviar',
        message:
            'Conéctate a internet antes de salir para no perderlas. Si sales '
            'ahora, se borran de este teléfono.',
        confirmLabel: 'Salir igual',
        cancelLabel: 'Quedarme',
        confirmColor: PlayfulColors.red,
      );
      if (!salir || !mounted) return;
    }
    await widget.state.cerrarSesion();
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _deleteAccount() async {
    // La ovejita triste, lo que se pierde y 10 segundos antes de poder
    // borrar.
    final confirmed = await confirmarBorrarCuenta(context);
    if (!confirmed) return;

    setState(() => _busy = true);
    try {
      await widget.state.borrarCuenta();
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      _toast(friendlyAuthError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = widget.state.auth.currentUser?.email;
    final age = widget.state.ageGroup;
    return AyudaAlEntrar(
      clave: 'ajustes',
      child: Scaffold(
        appBar: AppBar(title: const Text('Ajustes')),
        body: AbsorbPointer(
          absorbing: _busy,
          // Si la lista es más corta que la pantalla, abajo pasea la ovejita
          // (sin huecos vacíos: docs/diseno.md).
          child: ListaConOvejita(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              ListTile(
                leading: PlayerAvatar(
                  characterId: widget.state.mascot?.characterId ?? 'ovejita',
                  colorId: widget.state.profile?.avatarColor,
                  size: 44,
                ),
                title: const Text('Mi perfil'),
                subtitle: const Text(
                  'Tu nombre, el de tu ovejita y el color de tu ícono',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ProfileScreen(state: widget.state),
                    ),
                  );
                  if (mounted) setState(() {});
                },
              ),
              ListTile(
                leading: Icon(Icons.palette_outlined, color: AppColors.gold),
                title: const Text('Temas'),
                subtitle: Text(
                  'Colores del juego: ${Temas.instancia.actual.nombre}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const TemasScreen(),
                    ),
                  );
                  if (mounted) setState(() {});
                },
              ),
              if (email != null)
                ListTile(
                  leading: Icon(Icons.person_outline, color: AppColors.gold),
                  title: const Text('Cuenta'),
                  subtitle: Text(email),
                ),
              ListTile(
                leading: Icon(Icons.cake_outlined, color: AppColors.gold),
                title: const Text('Edad del jugador'),
                subtitle: Text(age.label),
                trailing: Icon(
                  Icons.lock_outline,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                onTap: _changeAge,
              ),
              ListTile(
                leading: Icon(Icons.pin_outlined, color: AppColors.gold),
                title: const Text('PIN de adulto'),
                subtitle: Text(switch (_hasPin) {
                  true => 'Activo',
                  false => 'Sin PIN: cualquiera puede cambiar la edad',
                  null => 'Cargando...',
                }),
                onTap: _hasPin == false
                    ? () => _createOrResetPin(reset: false)
                    : null,
                trailing: _hasPin == true
                    ? TextButton(
                        onPressed: () => _createOrResetPin(reset: true),
                        child: const Text('Olvidé el PIN'),
                      )
                    : null,
              ),
              ListTile(
                leading: Icon(Icons.family_restroom, color: AppColors.gold),
                title: const Text('Para padres'),
                subtitle: const Text(
                  'Resumen de la semana y tiempo de juego por día',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const PadresScreen()),
                ),
              ),
              const Divider(height: 32),
              const _SectionTitle('Sonido y avisos'),
              ListenableBuilder(
                listenable: widget.state.preferences,
                builder: (context, _) {
                  final p = widget.state.preferences;
                  return Column(
                    children: [
                      _Toggle(
                        icon: Icons.notifications_outlined,
                        title: 'Notificaciones',
                        subtitle:
                            'Recordatorio del reto diario y avisos de desafíos',
                        value: p.notifications,
                        onChanged: p.setNotifications,
                      ),
                      _Toggle(
                        icon: Icons.mail_outline,
                        title: 'Mensajes',
                        subtitle: 'Avisos de mensajes del rebaño y de amigos',
                        value: p.avisosMensajes,
                        onChanged: _setAvisosMensajes,
                      ),
                      _Toggle(
                        icon: Icons.volume_up_outlined,
                        title: 'Sonidos',
                        subtitle: 'Botones, aciertos y errores',
                        value: p.sounds,
                        onChanged: p.setSounds,
                      ),
                      _Toggle(
                        icon: Icons.music_note_outlined,
                        title: 'Música',
                        subtitle: 'Música de fondo',
                        value: p.music,
                        onChanged: p.setMusic,
                      ),
                      _Toggle(
                        icon: Icons.vibration,
                        title: 'Vibración',
                        subtitle: 'Golpes, caídas y errores',
                        value: p.vibration,
                        onChanged: p.setVibration,
                      ),
                    ],
                  );
                },
              ),
              const Divider(height: 32),
              SobreElJuego(
                titulo: (t) => _SectionTitle(t),
                onReiniciarAyudas: _reiniciarAyudas,
              ),
              const Divider(height: 32),
              const _SectionTitle('Actualizaciones'),
              const _UpdatesTile(),
              const Divider(height: 32),
              ListTile(
                leading: Icon(Icons.logout, color: AppColors.gold),
                title: const Text('Cerrar sesión'),
                onTap: _signOut,
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Borrar mi cuenta',
                  style: TextStyle(color: AppColors.error),
                ),
                onTap: _deleteAccount,
              ),
              const SizedBox(height: 24),
              Center(
                child: FutureBuilder<String>(
                  future: UpdateService.installedVersion(),
                  builder: (context, snap) => Text(
                    '${AppInfo.name} · versión ${snap.data ?? AppInfo.version}',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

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
      error = 'No hay conexión. Intenta de nuevo.';
    }
    if (!mounted) return;
    setState(() => _checking = false);
    if (release != null) {
      await showUpdateDialog(context, release);
      return;
    }
    showGameToast(context, error ?? 'Tienes la última versión.');
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(Icons.system_update_rounded, color: AppColors.gold),
      title: const Text('Buscar actualización'),
      subtitle: FutureBuilder<String>(
        future: UpdateService.installedVersion(),
        builder: (context, snap) =>
            Text('Versión instalada: ${snap.data ?? AppInfo.version}'),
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
