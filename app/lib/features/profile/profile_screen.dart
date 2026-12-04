import '../../core/guias/ayuda_al_entrar.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_dialog.dart';

import '../../core/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/diseno.dart';
import '../../core/ui/player_avatar.dart';
import '../../core/theme/app_style.dart';
import '../../core/errores/errores.dart';
import 'campo_nombre.dart';

/// Perfil del jugador: su ícono (la cabecita de su ovejita), su nombre, el
/// nombre de la ovejita y el color del ícono.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.state,
    this.cambiarNombre = false,
  });

  final AppState state;

  /// Abre directo la pregunta para cambiar el nombre (desde un aviso).
  final bool cambiarNombre;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final _playerName = TextEditingController(
    text: widget.state.profile?.displayName ?? '',
  );
  late final _mascotName = TextEditingController(
    text: widget.state.mascot?.name ?? '',
  );
  late String _color = widget.state.profile?.avatarColor ?? 'celeste';
  bool _saving = false;

  /// El nombre se edita solo después de confirmar (se cambia una sola vez).
  bool _editandoNombre = false;

  @override
  void initState() {
    super.initState();
    if (widget.cambiarNombre && !(widget.state.profile?.nombreFijo ?? true)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _quiereCambiarNombre();
      });
    }
  }

  @override
  void dispose() {
    _playerName.dispose();
    _mascotName.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_mascotName.text.trim().isEmpty) {
      showGameToast(context, 'Tu ovejita necesita un nombre.');
      return;
    }
    if (_editandoNombre && _playerName.text.trim().length < 3) {
      showGameToast(context, 'Tu nombre necesita al menos 3 letras.');
      return;
    }
    setState(() => _saving = true);
    try {
      if (_editandoNombre) {
        final problema = await guardarNombreJugador(
          widget.state,
          _playerName.text,
        );
        if (problema != null) {
          if (mounted) showGameToast(context, problema);
          return;
        }
      }
      final feo = await widget.state.problemaNombreOvejita(
        _mascotName.text,
      );
      if (feo != null) {
        if (mounted) showGameToast(context, feo);
        return;
      }
      await widget.state.updateProfile(
        avatarColor: _color,
        mascotName: _mascotName.text.trim(),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'profile_screen.save');
      if (mounted) {
        showGameToast(context, 'No se pudo guardar. Revisa tu conexión.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// El lápiz: avisa que el nombre se cambia una sola vez.
  Future<void> _quiereCambiarNombre() async {
    final si = await showGameDialog(
      context,
      title: '¿Cambiar tu nombre?',
      message:
          'Tu nombre se puede cambiar una sola vez. Después de este cambio '
          'queda fijo para siempre.',
      confirmLabel: 'Cambiarlo',
      cancelLabel: 'Dejarlo así',
    );
    if (si && mounted) setState(() => _editandoNombre = true);
  }

  InputDecoration _field(String label) => InputDecoration(
    labelText: label,
    labelStyle: TextStyle(color: AppColors.textSecondary),
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: AppColors.goldSoft),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: AppColors.gold, width: 1.5),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final mascot = widget.state.mascot;
    return AyudaAlEntrar(
      clave: 'perfil',
      flotante: true,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(
            'Mi perfil',
            style: TextStyle(color: AppColors.textPrimary),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: PlayerAvatar(
                characterId: mascot?.characterId ?? 'ovejita',
                colorId: _color,
                size: 120,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.state.levelName,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            if (_editandoNombre)
              CampoNombreJugador(
                state: widget.state,
                controller: _playerName,
                decoracion: _field('Tu nombre de jugador (lo ven todos)'),
              )
            else
              _NombreFijo(
                nombre: widget.state.profile?.displayName ?? '',
                decoracion: _field('Tu nombre de jugador (lo ven todos)'),
                onEditar: widget.state.profile?.nombreFijo ?? true
                    ? null
                    : _quiereCambiarNombre,
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _mascotName,
              maxLength: 30,
              textCapitalization: TextCapitalization.words,
              style: TextStyle(color: AppColors.textPrimary),
              decoration: _field(
                mascot?.characterId == 'ovejito'
                    ? 'Nombre de tu carnerito'
                    : 'Nombre de tu ovejita',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Color de tu ícono',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            AvatarColorPicker(
              selected: _color,
              onChanged: (c) => setState(() => _color = c),
            ),
            const SizedBox(height: 28),
            AppButton(
              label: 'Guardar',
              color: PlayfulColors.green,
              busy: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

/// El nombre de jugador sin poder escribirlo; con lápiz mientras le quede
/// su único cambio.
class _NombreFijo extends StatelessWidget {
  const _NombreFijo({
    required this.nombre,
    required this.decoracion,
    required this.onEditar,
  });

  final String nombre;
  final InputDecoration decoracion;
  final VoidCallback? onEditar;

  @override
  Widget build(BuildContext context) {
    final editar = onEditar;
    return InputDecorator(
      decoration: decoracion.copyWith(
        enabled: false,
        suffixIcon: editar == null
            ? null
            : IconButton(
                tooltip: 'Cambiar mi nombre',
                icon: Icon(Icons.edit_rounded, color: AppColors.gold),
                onPressed: editar,
              ),
        helperText: editar == null ? null : 'Se puede cambiar una sola vez',
      ),
      child: TextoUnaLinea(
        nombre,
        estilo: TextStyle(fontSize: 16, color: AppColors.textPrimary),
      ),
    );
  }
}
