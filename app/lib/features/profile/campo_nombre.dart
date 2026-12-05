import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/errores/errores.dart';
import '../../core/servidor/mensajes_servidor.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Lo que se puede escribir en el nombre de jugador (igual que el servidor):
/// letras, números, guión y guión bajo; sin espacios; hasta 20.
final formatoNombreJugador = <TextInputFormatter>[
  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9ÁÉÍÓÚÜÑáéíóúüñ_-]')),
  LengthLimitingTextInputFormatter(20),
];

/// Nombre de jugador con «Comprobar»: abajo, en chiquito, dice si está
/// libre y, si no, propone nombres libres para tocar.
class CampoNombreJugador extends StatefulWidget {
  const CampoNombreJugador({
    super.key,
    required this.state,
    required this.controller,
    required this.decoracion,
  });

  final AppState state;
  final TextEditingController controller;
  final InputDecoration decoracion;

  @override
  State<CampoNombreJugador> createState() => _CampoNombreJugadorState();
}

class _CampoNombreJugadorState extends State<CampoNombreJugador> {
  bool _buscando = false;

  /// null = sin comprobar; true libre; false ocupado o inválido.
  bool? _libre;
  String? _texto;
  List<String> _sugerencias = const [];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_cambio);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_cambio);
    super.dispose();
  }

  /// Al escribir, lo comprobado deja de valer.
  void _cambio() {
    if (_libre != null) {
      setState(() {
        _libre = null;
        _texto = null;
        _sugerencias = const [];
      });
    }
  }

  Future<void> _comprobar() async {
    final nombre = widget.controller.text.trim();
    if (nombre.isEmpty) return;
    setState(() => _buscando = true);
    try {
      final r = await widget.state.comprobarNombre(nombre);
      if (!mounted) return;
      final libre = r['libre'] == true;
      setState(() {
        _libre = libre;
        _texto = libre
            ? Interfaz.t('profile.campo_nombre.disponible', 'Disponible')
            : MensajesServidor.de(
                '${r['reason']}',
                Interfaz.t(
                  'profile.campo_nombre.ese_nombre_no_se_puede_usar',
                  'Ese nombre no se puede usar. Prueba con otro.',
                ),
              );
        _sugerencias = [
          for (final s in (r['sugerencias'] as List?) ?? const []) '$s',
        ];
      });
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'campo_nombre.comprobar');
      if (mounted) {
        setState(() {
          _libre = null;
          _texto = Interfaz.t(
            'profile.campo_nombre.para_comprobar_el_nombre_hace_falta',
            'Para comprobar el nombre hace falta conexión.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  void _usar(String s) {
    widget.controller.text = s;
    widget.controller.selection = TextSelection.collapsed(offset: s.length);
    setState(() {
      _libre = true;
      _texto = Interfaz.t('profile.campo_nombre.disponible_2', 'Disponible');
      _sugerencias = const [];
    });
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final acento = playful ? PlayfulColors.blue : AppColors.gold;
    final texto = _texto;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: widget.controller,
                inputFormatters: formatoNombreJugador,
                autocorrect: false,
                style: TextStyle(color: AppColors.textPrimary),
                decoration: widget.decoracion.copyWith(
                  helperText: Interfaz.t(
                    'profile.campo_nombre.sin_espacios_puedes_usar_y',
                    'Sin espacios. Puedes usar - y _',
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: BotonServidor(
                id: 'profile.campo_nombre.comprobar',
                child: TextButton(
                  onPressed: _buscando ? null : _comprobar,
                  child: _buscando
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          Interfaz.t(
                            'profile.campo_nombre.comprobar_2',
                            'Comprobar',
                          ),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: acento,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
        if (texto != null)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 2),
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _libre == true ? AppColors.success : AppColors.error,
              ),
            ),
          ),
        if (_sugerencias.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final s in _sugerencias)
                  ActionChip(
                    label: Text(
                      s,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    backgroundColor: Colors.white,
                    side: BorderSide(color: acento),
                    onPressed: () => _usar(s),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Guarda el nombre si cambió. Devuelve null si salió bien, o el texto a
/// mostrar si el servidor no lo aceptó.
Future<String?> guardarNombreJugador(AppState state, String nombre) async {
  final n = nombre.trim();
  if (n == (state.profile?.displayName ?? '')) return null;
  final r = await state.cambiarNombre(n);
  if (r['ok'] == true) return null;
  return MensajesServidor.de(
    '${r['reason']}',
    Interfaz.t(
      'profile.campo_nombre.ese_nombre_no_se_puede_usar_2',
      'Ese nombre no se puede usar. Prueba con otro.',
    ),
  );
}
