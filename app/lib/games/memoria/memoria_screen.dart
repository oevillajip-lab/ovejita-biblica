import 'package:material_ui/material_ui.dart';

import '../../core/ui/app_background.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/scene_text.dart';

/// Pantalla del juego de memoria. Por ahora es un esqueleto: muestra la
/// cantidad de parejas configurada desde el servidor.
class MemoriaScreen extends StatelessWidget {
  const MemoriaScreen({super.key, required this.pairs});

  final int pairs;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              const GameTopBar(title: 'Memoria'),
              Expanded(
                child: Center(
                  child: SceneText(
                    'Encuentra las $pairs parejas\n(muy pronto)',
                    fontSize: 22,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
