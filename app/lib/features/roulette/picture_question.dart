import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/content/personajes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/resources/recursos.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Pregunta con dibujos: "¿Dónde está Noé?" y tres personajes para tocar.
/// Devuelve true si acertó.
class PictureQuestionPage extends StatefulWidget {
  const PictureQuestionPage({super.key, required this.color});

  final Color color;

  /// Hay al menos tres personajes para chicos (la lista viene del servidor).
  static Future<bool> available() async {
    await Personajes.load();
    return personajes.where((p) => p.paraChicos).length >= 3;
  }

  @override
  State<PictureQuestionPage> createState() => _PictureQuestionPageState();
}

class _PictureQuestionPageState extends State<PictureQuestionPage> {
  final _rnd = math.Random();
  late final List<Personaje> _options;
  late final Personaje _answer;
  int? _chosen;

  @override
  void initState() {
    super.initState();
    final pool = personajes.where((p) => p.paraChicos).toList()..shuffle(_rnd);
    _options = pool.take(3).toList();
    _answer = _options[_rnd.nextInt(3)];
  }

  void _tap(int i) {
    if (_chosen != null) return;
    setState(() => _chosen = i);
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) Navigator.pop(context, _options[i] == _answer);
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: AppBackground(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: widget.color, width: 4),
                    ),
                    child: Text(
                      Interfaz.f(
                        'roulette.picture_question.donde_esta',
                        '¿Dónde está {1}?',
                        [_answer.nombre],
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: Column(
                      children: [
                        for (var i = 0; i < 3; i++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: _PictureOption(
                                p: _options[i],
                                state: _chosen == null
                                    ? 0
                                    : _options[i] == _answer
                                    ? 1
                                    : (_chosen == i ? 2 : 3),
                                onTap: () => _tap(i),
                              ),
                            ),
                          ),
                      ],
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

class _PictureOption extends StatelessWidget {
  const _PictureOption({
    required this.p,
    required this.state,
    required this.onTap,
  });

  final Personaje p;

  /// 0 normal, 1 correcta, 2 equivocada, 3 apagada.
  final int state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final border = switch (state) {
      1 => const Color(0xFF43A047),
      2 => const Color(0xFFE53935),
      _ => PlayfulColors.outline,
    };
    return BotonServidor(
      id: 'roulette.picture_question.toque_toque',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 250),
          opacity: state == 3 ? 0.4 : 1,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: state == 1 ? const Color(0xFFE8F5E9) : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: border, width: state == 0 ? 3 : 5),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  child: Image(
                    image: Recursos.instance.imagen(p.imagen),
                    fit: BoxFit.contain,
                  ),
                ),
                if (state == 1 || state == 2)
                  Icon(
                    state == 1
                        ? Icons.check_circle_rounded
                        : Icons.cancel_rounded,
                    color: border,
                    size: 44,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
