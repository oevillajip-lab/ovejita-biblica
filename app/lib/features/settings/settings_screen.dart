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
import 'voz_screen.dart';
import '../donaciones/donaciones_screen.dart';
import '../../core/errores/errores.dart';
import '../../core/guias/guias.dart';
import '../mascot/lista_con_ovejita.dart';
import '../../core/theme/temas.dart';
import '../temas/temas_screen.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';

part 'widgets/piezas.dart';

/// Ajustes: rango de edad (protegido con PIN de adulto), PIN, cerrar sesión
/// y borrar la cuenta (obligatorio para publicar en el App Store).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.state});

  final AppState state;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _donaciones = Donaciones.cargar();

  bool _busy = false;
  bool? _hasPin;

  /// Prende y apaga el «ocupado» (la lista no recibe toques mientras tanto).
  ///
  /// Los renglones de la lista llevan `key`: el renglón de la cuenta sale de
  /// la lista al cerrar sesión y, sin clave, Flutter reemparejaba los de
  /// abajo por posición y «Borrar mi cuenta» heredaba la marca de tinta de
  /// «Cerrar sesión».
  void _ocupado(bool si) {
    if (!mounted) return;
    setState(() => _busy = si);
  }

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
            Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                Interfaz.t(
                  'settings.settings_screen.quien_va_a_jugar',
                  '¿Quién va a jugar?',
                ),
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                Interfaz.t(
                  'settings.settings_screen.hay_dos_partidas_ninos_3_a',
                  'Hay dos partidas: niños (3 a 11 años) y mayores (desde 12). Cada una guarda sus puntos, su mapa, sus misiones y lo que leíste, y nunca se borra. Tu ovejita y su ropa siguen igual.',
                ),
                textAlign: TextAlign.center,
              ),
            ),
            for (final g in AgeGroup.values)
              ListTile(
                key: ValueKey('ajustes.edad.${g.name}'),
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
        message: Interfaz.t(
          'settings.settings_screen.para_cambiar_la_edad_un_adul',
          'Para cambiar la edad, un adulto tiene que escribir el PIN.',
        ),
      );
      if (pin == null || !mounted) return;
    }

    _ocupado(true);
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
            ? Interfaz.f(
                'settings.settings_screen.listo_ahora_el_juego_esta_pensado',
                'Listo: ahora el juego está pensado para "{1}".',
                [chosen.label],
              )
            : Interfaz.f(
                'settings.settings_screen.listo_ahora_juegas_en_la_partida',
                'Listo: ahora juegas en la partida de "{1}".',
                [chosen.label],
              ),
      );
    } catch (e) {
      _toast(friendlyAuthError(e));
    } finally {
      _ocupado(false);
    }
  }

  Future<void> _createOrResetPin({required bool reset}) async {
    final pin = TextEditingController();
    final repeat = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          reset
              ? Interfaz.t(
                  'settings.settings_screen.crear_un_pin_nuevo',
                  'Crear un PIN nuevo',
                )
              : Interfaz.t(
                  'settings.settings_screen.crear_pin_de_adulto',
                  'Crear PIN de adulto',
                ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (reset)
              Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  Interfaz.t(
                    'settings.settings_screen.solo_funciona_si_iniciaste_s',
                    'Solo funciona si iniciaste sesión hace menos de 10 minutos.',
                  ),
                ),
              ),
            PinField(
              controller: pin,
              label: Interfaz.t('settings.settings_screen.pin', 'PIN'),
              autofocus: true,
            ),
            const SizedBox(height: 12),
            PinField(
              controller: repeat,
              label: Interfaz.t(
                'settings.settings_screen.repetir_pin',
                'Repetir PIN',
              ),
            ),
          ],
        ),
        actions: [
          const BotonAyuda(clave: 'ajustes'),

          BotonServidor(
            id: 'settings.settings_screen.cancelar',
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                Interfaz.t('settings.settings_screen.cancelar_2', 'Cancelar'),
              ),
            ),
          ),
          BotonServidor(
            id: 'settings.settings_screen.guardar',
            child: TextButton(
              onPressed: () {
                if (pin.text.length == 4 && pin.text == repeat.text) {
                  Navigator.pop(context, pin.text);
                }
              },
              child: Text(
                Interfaz.t('settings.settings_screen.guardar_2', 'Guardar'),
              ),
            ),
          ),
        ],
      ),
    );
    if (value == null) return;
    _ocupado(true);
    try {
      final result = reset
          ? await _parental.resetPin(value)
          : await _parental.createPin(value);
      _toast(
        result.ok
            ? Interfaz.t(
                'settings.settings_screen.pin_guardado',
                'PIN guardado.',
              )
            : result.message,
      );
      await _loadPin();
    } catch (e) {
      _toast(friendlyAuthError(e));
    } finally {
      _ocupado(false);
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
      _toast(
        Interfaz.t(
          'settings.settings_screen.no_se_pudo_cambiar_revisa_tu',
          'No se pudo cambiar. Revisa tu conexión.',
        ),
      );
    }
  }

  Future<void> _reiniciarAyudas() async {
    final usuario = widget.state.auth.currentUser?.id;
    if (usuario == null) return;
    await Guias.reiniciar(usuario);
    _toast(
      Interfaz.t(
        'settings.settings_screen.listo_las_ayudas_vuelven_a_salir',
        'Listo: las ayudas vuelven a salir.',
      ),
    );
  }

  Future<void> _signOut() async {
    // Primero se manda lo jugado sin conexión: al salir se borra del
    // teléfono todo lo de esta cuenta.
    _ocupado(true);
    final faltan = await widget.state.enviarAntesDeSalir();
    if (!mounted) return;
    _ocupado(false);
    if (faltan > 0) {
      final salir = await showGameDialog(
        context,
        title: Interfaz.t(
          'settings.settings_screen.tienes_partidas_sin_enviar',
          'Tienes partidas sin enviar',
        ),
        message: Interfaz.t(
          'settings.settings_screen.conectate_a_internet_antes_d',
          'Conéctate a internet antes de salir para no perderlas. Si sales ahora, se borran de este teléfono.',
        ),
        confirmLabel: Interfaz.t(
          'settings.settings_screen.salir_igual',
          'Salir igual',
        ),
        cancelLabel: Interfaz.t(
          'settings.settings_screen.quedarme',
          'Quedarme',
        ),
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

    _ocupado(true);
    try {
      await widget.state.borrarCuenta();
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      _toast(friendlyAuthError(e));
    } finally {
      _ocupado(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = widget.state.auth.currentUser?.email;
    final age = widget.state.ageGroup;
    return AyudaAlEntrar(
      clave: 'ajustes',
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            Interfaz.t('settings.settings_screen.ajustes', 'Ajustes'),
          ),
        ),
        body: AbsorbPointer(
          absorbing: _busy,
          // Si la lista es más corta que la pantalla, abajo pasea la ovejita
          // (sin huecos vacíos: docs/diseno.md).
          child: ListaConOvejita(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              ListTile(
                key: const ValueKey('ajustes.perfil'),
                leading: PlayerAvatar(
                  characterId: widget.state.mascot?.characterId ?? 'ovejita',
                  colorId: widget.state.profile?.avatarColor,
                  size: 44,
                ),
                title: Text(
                  Interfaz.t('settings.settings_screen.mi_perfil', 'Mi perfil'),
                ),
                subtitle: Text(
                  Interfaz.t(
                    'settings.settings_screen.tu_nombre_el_de_tu_ovejita_y',
                    'Tu nombre, el de tu ovejita y el color de tu ícono',
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.of(context).push(
                    RutaServidor<void>(
                      builder: (_) => ProfileScreen(state: widget.state),
                    ),
                  );
                  if (mounted) setState(() {});
                },
              ),
              ListTile(
                key: const ValueKey('ajustes.temas'),
                leading: Icon(Icons.palette_outlined, color: AppColors.gold),
                title: Text(
                  Interfaz.t('settings.settings_screen.temas', 'Temas'),
                ),
                subtitle: Text(
                  Interfaz.f(
                    'settings.settings_screen.colores_del_juego',
                    'Colores del juego: {1}',
                    [Temas.instancia.actual.nombre],
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.of(context).push(
                    RutaServidor<void>(builder: (_) => const TemasScreen()),
                  );
                  if (mounted) setState(() {});
                },
              ),
              if (email != null)
                ListTile(
                  key: const ValueKey('ajustes.cuenta'),
                  leading: Icon(Icons.person_outline, color: AppColors.gold),
                  title: Text(
                    Interfaz.t('settings.settings_screen.cuenta', 'Cuenta'),
                  ),
                  subtitle: Text(email),
                ),
              ListTile(
                key: const ValueKey('ajustes.edad'),
                leading: Icon(Icons.cake_outlined, color: AppColors.gold),
                title: Text(
                  Interfaz.t(
                    'settings.settings_screen.edad_del_jugador',
                    'Edad del jugador',
                  ),
                ),
                subtitle: Text(age.label),
                trailing: Icon(
                  Icons.lock_outline,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                onTap: _changeAge,
              ),
              ListTile(
                key: const ValueKey('ajustes.pin'),
                leading: Icon(Icons.pin_outlined, color: AppColors.gold),
                title: Text(
                  Interfaz.t(
                    'settings.settings_screen.pin_de_adulto',
                    'PIN de adulto',
                  ),
                ),
                subtitle: Text(switch (_hasPin) {
                  true => Interfaz.t(
                    'settings.settings_screen.activo',
                    'Activo',
                  ),
                  false => Interfaz.t(
                    'settings.settings_screen.sin_pin_cualquiera_puede_cambiar_la',
                    'Sin PIN: cualquiera puede cambiar la edad',
                  ),
                  null => 'Cargando...',
                }),
                onTap: _hasPin == false
                    ? () => _createOrResetPin(reset: false)
                    : null,
                trailing: _hasPin == true
                    ? BotonServidor(
                        id: 'settings.settings_screen.olvide_el_pin',
                        child: TextButton(
                          onPressed: () => _createOrResetPin(reset: true),
                          child: Text(
                            Interfaz.t(
                              'settings.settings_screen.olvide_el_pin_2',
                              'Olvidé el PIN',
                            ),
                          ),
                        ),
                      )
                    : null,
              ),
              ListTile(
                key: const ValueKey('ajustes.padres'),
                leading: Icon(Icons.family_restroom, color: AppColors.gold),
                title: Text(
                  Interfaz.t(
                    'settings.settings_screen.para_padres',
                    'Para padres',
                  ),
                ),
                subtitle: Text(
                  Interfaz.t(
                    'settings.settings_screen.resumen_de_la_semana_y_tiemp',
                    'Resumen de la semana y tiempo de juego por día',
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  RutaServidor<void>(builder: (_) => const PadresScreen()),
                ),
              ),
              // Donaciones: aparece cuando el servidor la activa.
              FutureBuilder<Donaciones>(
                future: _donaciones,
                initialData: Donaciones.ultima,
                builder: (context, snap) {
                  final d = snap.data;
                  if (d == null || !d.activo) return const SizedBox.shrink();
                  return ListTile(
                    leading: Icon(
                      Icons.volunteer_activism_outlined,
                      color: AppColors.gold,
                    ),
                    title: Text(d.boton),
                    subtitle: d.titulo.isEmpty ? null : Text(d.titulo),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      RutaServidor<void>(
                        builder: (_) => const DonacionesScreen(),
                      ),
                    ),
                  );
                },
              ),
              const Divider(height: 32),
              _SectionTitle(
                Interfaz.t(
                  'settings.settings_screen.sonido_y_avisos',
                  'Sonido y avisos',
                ),
              ),
              ListenableBuilder(
                listenable: widget.state.preferences,
                builder: (context, _) {
                  final p = widget.state.preferences;
                  return Column(
                    children: [
                      _Toggle(
                        icon: Icons.notifications_outlined,
                        title: Interfaz.t(
                          'settings.settings_screen.notificaciones',
                          'Notificaciones',
                        ),
                        subtitle: Interfaz.t(
                          'settings.settings_screen.recordatorio_del_reto_diario_y_avisos',
                          'Recordatorio del reto diario y avisos de desafíos',
                        ),
                        value: p.notifications,
                        onChanged: p.setNotifications,
                      ),
                      _Toggle(
                        icon: Icons.mail_outline,
                        title: Interfaz.t(
                          'settings.settings_screen.mensajes',
                          'Mensajes',
                        ),
                        subtitle: Interfaz.t(
                          'settings.settings_screen.avisos_de_mensajes_del_rebano_y',
                          'Avisos de mensajes del rebaño y de amigos',
                        ),
                        value: p.avisosMensajes,
                        onChanged: _setAvisosMensajes,
                      ),
                      _Toggle(
                        icon: Icons.volume_up_outlined,
                        title: Interfaz.t(
                          'settings.settings_screen.sonidos',
                          'Sonidos',
                        ),
                        subtitle: Interfaz.t(
                          'settings.settings_screen.botones_aciertos_y_errores',
                          'Botones, aciertos y errores',
                        ),
                        value: p.sounds,
                        onChanged: p.setSounds,
                      ),
                      _Toggle(
                        icon: Icons.music_note_outlined,
                        title: Interfaz.t(
                          'settings.settings_screen.musica',
                          'Música',
                        ),
                        subtitle: Interfaz.t(
                          'settings.settings_screen.musica_de_fondo',
                          'Música de fondo',
                        ),
                        value: p.music,
                        onChanged: p.setMusic,
                      ),
                      _Toggle(
                        icon: Icons.vibration,
                        title: Interfaz.t(
                          'settings.settings_screen.vibracion',
                          'Vibración',
                        ),
                        subtitle: Interfaz.t(
                          'settings.settings_screen.golpes_caidas_y_errores',
                          'Golpes, caídas y errores',
                        ),
                        value: p.vibration,
                        onChanged: p.setVibration,
                      ),
                    ],
                  );
                },
              ),
              ListTile(
                key: const ValueKey('ajustes.voz'),
                leading: Icon(
                  Icons.record_voice_over_outlined,
                  color: AppColors.gold,
                ),
                title: Text(
                  Interfaz.t(
                    'settings.settings_screen.voz_de_la_ovejita',
                    'Voz de la ovejita',
                  ),
                ),
                subtitle: Text(
                  Interfaz.t(
                    'settings.settings_screen.que_tan_rapido_lee_y_con_que',
                    'Qué tan rápido lee y con qué voz',
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(
                  context,
                ).push(RutaServidor<void>(builder: (_) => const VozScreen())),
              ),
              const Divider(height: 32),
              SobreElJuego(
                titulo: (t) => _SectionTitle(t),
                onReiniciarAyudas: _reiniciarAyudas,
              ),
              const Divider(height: 32),
              _SectionTitle(
                Interfaz.t(
                  'settings.settings_screen.actualizaciones',
                  'Actualizaciones',
                ),
              ),
              const _UpdatesTile(),
              const Divider(height: 32),
              ListTile(
                key: const ValueKey('ajustes.cerrar_sesion'),
                leading: Icon(Icons.logout, color: AppColors.gold),
                title: Text(
                  Interfaz.t(
                    'settings.settings_screen.cerrar_sesion',
                    'Cerrar sesión',
                  ),
                ),
                onTap: _signOut,
              ),
              ListTile(
                key: const ValueKey('ajustes.borrar_cuenta'),
                leading: const Icon(
                  Icons.delete_outline,
                  color: AppColors.error,
                ),
                title: Text(
                  Interfaz.t(
                    'settings.settings_screen.borrar_mi_cuenta',
                    'Borrar mi cuenta',
                  ),
                  style: TextStyle(color: AppColors.error),
                ),
                onTap: _deleteAccount,
              ),
              const SizedBox(height: 24),
              Center(
                child: FutureBuilder<String>(
                  future: UpdateService.installedVersion(),
                  builder: (context, snap) => Text(
                    Interfaz.f(
                      'settings.settings_screen.version',
                      '{1} · versión {2}',
                      [AppInfo.name, snap.data ?? AppInfo.version],
                    ),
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
