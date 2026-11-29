import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/profile/age_group.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import 'steps/age_step.dart';
import 'steps/variant_step.dart';
import 'steps/name_step.dart';

/// Creación del personaje en 3 pasos: rango de edad, ovejita u ovejito, y nombre.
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
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = widget.state.error;
  }

  bool get _canContinue => switch (_step) {
        0 => _ageGroup != null,
        1 => true,
        _ => _name.trim().isNotEmpty,
      };

  Future<void> _next() async {
    if (_step < 2) {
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
      );
    } catch (_) {
      setState(() => _error = 'No pudimos guardar tu personaje. Revisa tu conexión y vuelve a intentar.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Desde que se elige la edad, la pantalla ya usa el estilo de ese perfil.
    final theme = AppTheme.forAgeGroup(_ageGroup ?? widget.state.ageGroup);

    final steps = [
      AgeStep(selected: _ageGroup, onSelected: (g) => setState(() => _ageGroup = g)),
      VariantStep(
        selected: _characterId,
        onSelected: (id) => setState(() => _characterId = id),
      ),
      NameStep(
        characterId: _characterId,
        initialName: _name,
        onChanged: (v) => setState(() => _name = v),
      ),
    ];

    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(
          leading: _step > 0
              ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => _step--))
              : null,
          title: _StepDots(current: _step, total: steps.length),
          actions: [
            TextButton(onPressed: widget.state.auth.signOut, child: const Text('Salir')),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(child: steps[_step]),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.error)),
                ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: OutlinedButton(
                  onPressed: _canContinue && !_saving ? _next : null,
                  child: _saving
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(_step < 2 ? 'Siguiente' : '¡Listo!'),
                ),
              ),
            ],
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
