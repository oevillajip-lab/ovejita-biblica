import 'package:material_ui/material_ui.dart';

import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/resources/recursos.dart';
import '../../core/ui/encoger.dart';

/// Pantalla de inicio de un juego: historia bíblica, consejos y botón.
/// Entra siempre entera, parada o acostada: lo que no cabe se achica, nunca
/// hay que bajar para ver el botón de jugar.
class GameIntro extends StatelessWidget {
  const GameIntro({
    super.key,
    required this.title,
    required this.reference,
    required this.story,
    required this.tips,
    required this.onStart,
    this.background,
    this.art,
    this.level,
  });

  final String title, reference, story;
  final List<(IconData, String)> tips;
  final VoidCallback onStart;
  final String? background;
  final Widget? art;
  final int? level;

  @override
  Widget build(BuildContext context) {
    final historia = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xF2FFFBF0),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF5D4037), width: 3),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: Color(0xFF3E2723),
            ),
          ),
          Text(
            reference,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF8D6E63),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            story,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              height: 1.35,
              color: Color(0xFF3E2723),
            ),
          ),
        ],
      ),
    );
    final consejos = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xE6FFFFFF),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (icon, text) in tips)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Icon(icon, color: const Color(0xFF5D4037)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      text,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF3E2723),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    final jugar = BotonServidor(
      id: 'comun.game_kit.play_arrow_rounded',
      child: FilledButton.icon(
        onPressed: onStart,
        icon: const Icon(Icons.play_arrow_rounded),
        label: Text(
          level != null
              ? Interfaz.f(
                  'comun.game_kit.a_jugar_nivel',
                  '¡A jugar! · Nivel {1}',
                  [level],
                )
              : Interfaz.t('comun.game_kit.a_jugar', '¡A jugar!'),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF43A047),
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 14),
        ),
      ),
    );
    // La mascota (o el dibujo) toma solo el lugar que sobra.
    Widget dibujo() => art == null
        ? const SizedBox.shrink()
        : FittedBox(fit: BoxFit.scaleDown, child: art);

    return Stack(
      children: [
        if (background != null)
          Positioned.fill(
            child: Opacity(
              opacity: 0.85,
              child: Image(
                image: Recursos.instance.imagen(background!),
                fit: BoxFit.cover,
              ),
            ),
          ),
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: LayoutBuilder(
              builder: (context, box) {
                if (box.maxWidth > box.maxHeight * 1.2) {
                  // Acostado: la historia y la mascota a la izquierda; los
                  // consejos y el botón a la derecha.
                  return Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            Flexible(child: Encoger(child: historia)),
                            if (art != null) ...[
                              const SizedBox(height: 6),
                              Expanded(child: dibujo()),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          children: [
                            Expanded(child: Encoger(child: consejos)),
                            const SizedBox(height: 10),
                            jugar,
                          ],
                        ),
                      ),
                    ],
                  );
                }
                // Parado: todo en columna, el botón siempre abajo.
                return Column(
                  children: [
                    Flexible(flex: 3, child: Encoger(child: historia)),
                    if (art != null) ...[
                      const SizedBox(height: 6),
                      Expanded(flex: 3, child: dibujo()),
                    ],
                    const SizedBox(height: 8),
                    Flexible(flex: 3, child: Encoger(child: consejos)),
                    const SizedBox(height: 12),
                    jugar,
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
