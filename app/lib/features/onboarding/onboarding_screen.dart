import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/profile/age_group.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import 'steps/age_step.dart';
import 'steps/variant_step.dart';
import 'steps/name_step.dart';
import 'steps/pin_step.dart';
import '../../core/errores/errores.dart';
import '../../core/theme/temas.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Creación del personaje: rango de edad, ovejita u ovejito, nombre y, en
/// perfiles de niños, un PIN de adulto.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.state});

  final AppState state;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  AgeGroup? _ageGroup;
  String _characterId = 'ovejita';
  String _name = '';
  String _avatarColor = 'celeste';
  String? _pin;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = widget.state.error;
  }

  /// Los perfiles de niños suman el paso del PIN de adulto.
  int get _lastStep => (_ageGroup?.isKid ?? false) ? 3 : 2;

  bool get _canContinue => switch (_step) {
    0 => _ageGroup != null,
    1 => true,
    2 => _name.trim().isNotEmpty,
    _ => _pin != null,
  };

  Future<void> _next() async {
    // El nombre de la ovejita: sin palabras feas.
    if (_step == 2) {
      final problema = await widget.state.problemaNombreOvejita(_name);
      if (!mounted) return;
      if (problema != null) {
        setState(() => _error = problema);
        return;
      }
      setState(() => _error = null);
    }
    if (_step < _lastStep) {
      setState(() => _step++);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.state.completeOnboarding(
        ageGroup: _ageGroup!,
        mascotName: _name,
        characterId: _characterId,
        avatarColor: _avatarColor,
        parentalPin: (_ageGroup?.isKid ?? false) ? _pin : null,
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'onboarding_screen.next');
      setState(
        () => _error = Interfaz.t(
          'onboarding.onboarding_screen.no_pudimos_guardar_tu_personaje_revisa',
          'No pudimos guardar tu personaje. Revisa tu conexión y vuelve a intentar.',
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // El tema del juego (el de niños viene puesto; se cambia en Ajustes).
    final theme = AppTheme.de(Temas.instancia.actual);
    // La barra va sobre la escena: de noche, en niños, letra clara.
    final barraClara =
        theme.extension<AppStyleData>()?.isPlayful == true &&
        DayPhase.now() == DayPhase.night;

    final steps = [
      AgeStep(
        selected: _ageGroup,
        onSelected: (g) => setState(() => _ageGroup = g),
      ),
      VariantStep(
        selected: _characterId,
        onSelected: (id) => setState(() => _characterId = id),
      ),
      NameStep(
        characterId: _characterId,
        initialName: _name,
        onChanged: (v) => setState(() => _name = v),
        avatarColor: _avatarColor,
        onAvatarColor: (c) => setState(() => _avatarColor = c),
      ),
      PinStep(onChanged: (v) => setState(() => _pin = v)),
    ];

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 0) setState(() => _step--);
      },
      child: Theme(
        data: theme,
        child: Scaffold(
          appBar: AppBar(
            foregroundColor: barraClara ? Colors.white : null,
            leading: _step > 0
                ? BotonServidor(
                    id: 'onboarding.onboarding_screen.arrow_back',
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => setState(() => _step--),
                    ),
                  )
                : null,
            title: _StepDots(current: _step, total: _lastStep + 1),
            actions: [
              BotonServidor(
                id: 'onboarding.onboarding_screen.salir',
                child: TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: barraClara ? Colors.white : null,
                  ),
                  onPressed: widget.state.cerrarSesion,
                  child: Text(
                    Interfaz.t('onboarding.onboarding_screen.salir_2', 'Salir'),
                  ),
                ),
              ),
            ],
          ),
          extendBodyBehindAppBar: true,
          body: AppBackground(
            showHills: false,
            child: SafeArea(
              child: Column(
                children: [
                  Expanded(child: steps[_step]),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.error),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: AppButton(
                      id: 'onboarding.onboarding_screen.boton',
                      label: _step < _lastStep
                          ? Interfaz.t(
                              'onboarding.onboarding_screen.siguiente',
                              'Siguiente',
                            )
                          : Interfaz.t(
                              'onboarding.onboarding_screen.listo',
                              '¡Listo!',
                            ),
                      color: _step < _lastStep
                          ? PlayfulColors.blue
                          : PlayfulColors.green,
                      busy: _saving,
                      onPressed: _canContinue ? _next : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StepDots extends StatelessWidget {
  const _StepDots({required this.current, required this.total});

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(total, (i) {
        final active = i == current;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: active ? 22 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: active ? AppColors.gold : AppColors.goldSoft,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }
}
