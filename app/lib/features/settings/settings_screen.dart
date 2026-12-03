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
import '../../core/ui/grilla/grilla_botones.dart';
import '../../core/errores/errores.dart';
import '../../core/guias/guias.dart';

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
                    ? const Icon(Icons.check, color: AppColors.gold)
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

  /// Abre una página sencilla con [hijo] (Sobre el juego, actualizaciones).
  Future<void> _pagina(String titulo, Widget hijo) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(titulo)),
            body: ListView(children: [hijo]),
          ),
        ),
      );

  Future<void> _pin() async {
    if (_hasPin == false) return _createOrResetPin(reset: false);
    if (_hasPin == true) return _createOrResetPin(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final email = widget.state.auth.currentUser?.email;
    final age = widget.state.ageGroup;
    final p = widget.state.preferences;
    String si(bool v) => v ? 'Sí' : 'No';
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    PlayerAvatar(
                      characterId:
                          widget.state.mascot?.characterId ?? 'ovejita',
                      colorId: widget.state.profile?.avatarColor,
                      size: 40,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        email ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListenableBuilder(
                    listenable: p,
                    builder: (context, _) => GrillaBotones(
                      pantalla: 'ajustes',
                      botones: [
                        BotonGrilla(
                          id: 'perfil',
                          titulo: 'Mi perfil',
                          icono: Icons.face_outlined,
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    ProfileScreen(state: widget.state),
                              ),
                            );
                            if (mounted) setState(() {});
                          },
                        ),
                        BotonGrilla(
                          id: 'edad',
                          titulo: 'Edad: ${age.label}',
                          icono: Icons.cake_outlined,
                          onTap: _changeAge,
                        ),
                        BotonGrilla(
                          id: 'pin',
                          titulo: switch (_hasPin) {
                            true => 'PIN: activo',
                            false => 'Crear PIN',
                            null => 'PIN…',
                          },
                          icono: Icons.pin_outlined,
                          onTap: _hasPin == null ? null : _pin,
                        ),
                        BotonGrilla(
                          id: 'padres_resumen',
                          titulo: 'Para padres',
                          icono: Icons.family_restroom,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const PadresScreen(),
                            ),
                          ),
                        ),
                        BotonGrilla(
                          id: 'notificaciones',
                          titulo: 'Avisos: ${si(p.notifications)}',
                          icono: p.notifications
                              ? Icons.notifications_active_outlined
                              : Icons.notifications_off_outlined,
                          onTap: () => p.setNotifications(!p.notifications),
                        ),
                        BotonGrilla(
                          id: 'mensajes',
                          titulo: 'Mensajes: ${si(p.avisosMensajes)}',
                          icono: Icons.mail_outline,
                          onTap: () => _setAvisosMensajes(!p.avisosMensajes),
                        ),
                        BotonGrilla(
                          id: 'sonidos',
                          titulo: 'Sonidos: ${si(p.sounds)}',
                          icono: p.sounds
                              ? Icons.volume_up_outlined
                              : Icons.volume_off_outlined,
                          onTap: () => p.setSounds(!p.sounds),
                        ),
                        BotonGrilla(
                          id: 'musica',
                          titulo: 'Música: ${si(p.music)}',
                          icono: p.music
                              ? Icons.music_note_outlined
                              : Icons.music_off_outlined,
                          onTap: () => p.setMusic(!p.music),
                        ),
                        BotonGrilla(
                          id: 'vibracion',
                          titulo: 'Vibración: ${si(p.vibration)}',
                          icono: Icons.vibration,
                          onTap: () => p.setVibration(!p.vibration),
                        ),
                        BotonGrilla(
                          id: 'sobre',
                          titulo: 'Sobre el juego',
                          icono: Icons.info_outline,
                          onTap: () => _pagina(
                            'Sobre el juego',
                            SobreElJuego(
                              titulo: (t) => _SectionTitle(t),
                              onReiniciarAyudas: _reiniciarAyudas,
                            ),
                          ),
                        ),
                        BotonGrilla(
                          id: 'actualizaciones',
                          titulo: 'Actualizar',
                          icono: Icons.system_update_outlined,
                          onTap: () =>
                              _pagina('Actualizaciones', const _UpdatesTile()),
                        ),
                        BotonGrilla(
                          id: 'cerrar',
                          titulo: 'Cerrar sesión',
                          icono: Icons.logout,
                          onTap: _signOut,
                        ),
                        BotonGrilla(
                          id: 'borrar',
                          titulo: 'Borrar cuenta',
                          icono: Icons.delete_outline,
                          color: AppColors.error,
                          onTap: _deleteAccount,
                        ),
                      ],
                    ),
                  ),
                ),
                FutureBuilder<String>(
                  future: UpdateService.installedVersion(),
                  builder: (context, snap) => Text(
                    '${AppInfo.name} · versión ${snap.data ?? AppInfo.version}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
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
      style: const TextStyle(
        fontWeight: FontWeight.w700,
        color: AppColors.textSecondary,
      ),
    ),
  );
}

/// Fila que abre otra pantalla.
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
      leading: const Icon(Icons.system_update_rounded, color: AppColors.gold),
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
