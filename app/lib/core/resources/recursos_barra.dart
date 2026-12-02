import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_style.dart';
import 'recursos.dart';
import '../ui/glifo.dart';

/// Barrita que muestra cuánto falta descargar de los recursos del juego.
/// Desaparece sola cuando está todo en el teléfono.
class RecursosBarra extends StatelessWidget {
  const RecursosBarra({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<RecursosProgreso>(
      valueListenable: Recursos.instance.progreso,
      builder: (context, p, _) => AnimatedSize(
        duration: const Duration(milliseconds: 300),
        child: p.completo
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Semantics(
                  label: 'Descargando recursos del juego',
                  value: '${(p.fraccion * 100).round()} por ciento',
                  child: Row(
                    children: [
                      const GlifoIcon(
                        Glifo.descargar,
                        size: 18,
                        color: AppColors.textPrimary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: p.fraccion,
                            minHeight: 8,
                            color: PlayfulColors.green,
                            backgroundColor: const Color(0xFFE3DED3),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Descargando ${(p.fraccion * 100).round()}%',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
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
