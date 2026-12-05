import 'package:material_ui/material_ui.dart';

import '../ui/app_background.dart';
import '../theme/app_style.dart';
import 'recursos.dart';
import '../interfaz/interfaz.dart';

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
                  label: Interfaz.t(
                    'resources.recursos_barra.descargando_recursos_del_jue',
                    'Descargando recursos del juego',
                  ),
                  value: Interfaz.f(
                    'resources.recursos_barra.por_ciento',
                    '{1} por ciento',
                    [(p.fraccion * 100).floor().clamp(0, 99)],
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.cloud_download_rounded,
                        size: 18,
                        color: TextoFondo.fuerte(context),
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
                        Interfaz.f(
                          'resources.recursos_barra.descargando',
                          'Descargando {1}%',
                          [(p.fraccion * 100).floor().clamp(0, 99)],
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: TextoFondo.fuerte(context),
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
