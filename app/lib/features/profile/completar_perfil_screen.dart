import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/errores/errores.dart';
import '../../core/servidor/mensajes_servidor.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/scene_text.dart';
import '../desafio/insignia.dart';
import '../mascot/mascot_avatar.dart';
import '../../core/mascot/mascot_mood.dart';
import 'campo_nombre.dart';
import '../../core/interfaz/interfaz.dart';

/// Meses para elegir el cumpleaños. Getter y no `final`: un `final` de
/// nivel superior se calcula una sola vez y queda cacheado, así que no
/// tomaría los textos que el servidor cambie.
List<String> get mesesDelAnio => [
  Interfaz.t('profile.completar_perfil_screen.enero', 'Enero'),
  Interfaz.t('profile.completar_perfil_screen.febrero', 'Febrero'),
  Interfaz.t('profile.completar_perfil_screen.marzo', 'Marzo'),
  Interfaz.t('profile.completar_perfil_screen.abril', 'Abril'),
  Interfaz.t('profile.completar_perfil_screen.mayo', 'Mayo'),
  Interfaz.t('profile.completar_perfil_screen.junio', 'Junio'), //
  Interfaz.t('profile.completar_perfil_screen.julio', 'Julio'),
  Interfaz.t('profile.completar_perfil_screen.agosto', 'Agosto'),
  Interfaz.t('profile.completar_perfil_screen.septiembre', 'Septiembre'),
  Interfaz.t('profile.completar_perfil_screen.octubre', 'Octubre'),
  Interfaz.t('profile.completar_perfil_screen.noviembre', 'Noviembre'),
  Interfaz.t('profile.completar_perfil_screen.diciembre', 'Diciembre'),
];

/// Lo que ahora es obligatorio y le falta al jugador: nombre de jugador
/// (único), nombre de la ovejita y cumpleaños (día y mes). Sale una sola
/// vez, hasta completarlo; para los nuevos, después de crear el personaje.
class CompletarPerfilScreen extends StatefulWidget {
  const CompletarPerfilScreen({super.key, required this.state});

  final AppState state;

  @override
  State<CompletarPerfilScreen> createState() => _CompletarPerfilScreenState();
}

class _CompletarPerfilScreenState extends State<CompletarPerfilScreen> {
  late final _nombre = TextEditingController(
    text: widget.state.profile?.displayName ?? '',
  );
  late final _ovejita = TextEditingController(
    text: widget.state.mascot?.name ?? '',
  );
  late int? _dia = widget.state.profile?.cumpleDia;
  late int? _mes = widget.state.profile?.cumpleMes;
  bool _guardando = false;

  @override
  void dispose() {
    _nombre.dispose();
    _ovejita.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final app = widget.state;
    String? problema;
    if (_nombre.text.trim().length < 3) {
      problema = Interfaz.t(
        'profile.completar_perfil_screen.tu_nombre_de_jugador_necesita_al',
        'Tu nombre de jugador necesita al menos 3 letras.',
      );
    } else if (_ovejita.text.trim().isEmpty) {
      problema = Interfaz.t(
        'profile.completar_perfil_screen.tu_ovejita_necesita_un_nombre',
        'Tu ovejita necesita un nombre.',
      );
    } else if (_dia == null || _mes == null) {
      problema = Interfaz.t(
        'profile.completar_perfil_screen.elige_el_dia_y_el_mes',
        'Elige el día y el mes de tu cumpleaños.',
      );
    }
    if (problema != null) {
      showGameToast(context, problema);
      return;
    }
    setState(() => _guardando = true);
    try {
      final rechazo = await guardarNombreJugador(app, _nombre.text);
      if (rechazo != null) {
        if (mounted) showGameToast(context, rechazo);
        return;
      }
      if (_ovejita.text.trim() != (app.mascot?.name ?? '')) {
        final feo = await app.problemaNombreOvejita(_ovejita.text);
        if (feo != null) {
          if (mounted) showGameToast(context, feo);
          return;
        }
        await app.updateProfile(mascotName: _ovejita.text.trim());
      }
      final perfil = app.profile;
      if (perfil?.cumpleDia != _dia || perfil?.cumpleMes != _mes) {
        final r = await app.guardarCumple(_dia!, _mes!);
        if (r['ok'] != true) {
          if (mounted) {
            showGameToast(
              context,
              MensajesServidor.de(
                '${r['reason']}',
                Interfaz.t(
                  'profile.completar_perfil_screen.no_se_pudo_guardar_el_cumpleanos',
                  'No se pudo guardar el cumpleaños.',
                ),
              ),
            );
          }
          return;
        }
      }
      // Listo: el inicio aparece solo (el perfil ya está completo).
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'completar_perfil.guardar');
      if (mounted) {
        showGameToast(
          context,
          Interfaz.t(
            'profile.completar_perfil_screen.no_se_pudo_guardar_revisa_tu',
            'No se pudo guardar. Revisa tu conexión.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  InputDecoration _campo(String label, EstiloDesafio e) => InputDecoration(
    labelText: label,
    labelStyle: TextStyle(color: AppColors.textSecondary),
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: e.borde, width: e.ninos ? 2.5 : 1),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: e.acento, width: 2),
    ),
  );

  Widget _desplegable<T>({
    required String titulo,
    required T? valor,
    required List<DropdownMenuItem<T>> opciones,
    required ValueChanged<T?> onCambio,
    required EstiloDesafio e,
  }) => DropdownButtonFormField<T>(
    initialValue: valor,
    items: opciones,
    onChanged: onCambio,
    dropdownColor: Colors.white,
    style: TextStyle(fontSize: 16, color: AppColors.textPrimary),
    decoration: _campo(titulo, e),
  );

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final playful = AppStyleData.of(context).isPlayful;
    final mascot = widget.state.mascot;
    final ovejito = mascot?.characterId == 'ovejito';
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                SceneText(
                  playful
                      ? Interfaz.t(
                          'profile.completar_perfil_screen.completa_tu_perfil',
                          '¡COMPLETA TU PERFIL!',
                        )
                      : Interfaz.t(
                          'profile.completar_perfil_screen.completa_tu_perfil_2',
                          'Completa tu perfil',
                        ),
                  fontSize: playful ? 26 : 20,
                ),
                const SizedBox(height: 8),
                if (mascot != null)
                  Center(
                    child: MascotAvatar(
                      characterId: mascot.characterId,
                      mood: MascotMood.happy,
                      accessories: mascot.equippedAccessories,
                      size: 140,
                    ),
                  ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: e.tarjeta(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        Interfaz.t(
                          'profile.completar_perfil_screen.tu_nombre_de_jugador_es_unico',
                          'Tu nombre de jugador es único: así te encuentran tus amigos. Y en tu cumpleaños, tu ovejita te tiene una sorpresa.',
                        ),
                        style: TextStyle(fontSize: 15, color: e.texto),
                      ),
                      const SizedBox(height: 14),
                      CampoNombreJugador(
                        state: widget.state,
                        controller: _nombre,
                        decoracion: _campo(
                          Interfaz.t(
                            'profile.completar_perfil_screen.tu_nombre_de_jugador',
                            'Tu nombre de jugador',
                          ),
                          e,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _ovejita,
                        maxLength: 30,
                        textCapitalization: TextCapitalization.words,
                        style: TextStyle(color: AppColors.textPrimary),
                        decoration: _campo(
                          ovejito
                              ? Interfaz.t(
                                  'profile.completar_perfil_screen.nombre_de_tu_carnerito',
                                  'Nombre de tu carnerito',
                                )
                              : Interfaz.t(
                                  'profile.completar_perfil_screen.nombre_de_tu_ovejita',
                                  'Nombre de tu ovejita',
                                ),
                          e,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        Interfaz.t(
                          'profile.completar_perfil_screen.tu_cumpleanos',
                          'Tu cumpleaños',
                        ),
                        style: e.nombre,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: _desplegable<int>(
                              titulo: Interfaz.t(
                                'profile.completar_perfil_screen.dia',
                                'Día',
                              ),
                              valor: _dia,
                              e: e,
                              opciones: [
                                for (var d = 1; d <= 31; d++)
                                  DropdownMenuItem(value: d, child: Text('$d')),
                              ],
                              onCambio: (v) => setState(() => _dia = v),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 3,
                            child: _desplegable<int>(
                              titulo: Interfaz.t(
                                'profile.completar_perfil_screen.mes',
                                'Mes',
                              ),
                              valor: _mes,
                              e: e,
                              opciones: [
                                for (final (i, m) in mesesDelAnio.indexed)
                                  DropdownMenuItem(
                                    value: i + 1,
                                    child: Text(m),
                                  ),
                              ],
                              onCambio: (v) => setState(() => _mes = v),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                AppButton(
                  id: 'profile.completar_perfil_screen.guardar',
                  label: Interfaz.t(
                    'profile.completar_perfil_screen.guardar_2',
                    'Guardar',
                  ),
                  color: PlayfulColors.green,
                  busy: _guardando,
                  onPressed: _guardar,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
