import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/nav_buttons.dart';

/// Pantalla del juego de memoria. Por ahora es un esqueleto: muestra la
/// cantidad de parejas configurada desde el servidor.
class MemoriaScreen extends StatelessWidget {
  const MemoriaScreen({super.key, required this.pairs});

  final int pairs;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              const GameTopBar(title: 'Memoria'),
              Expanded(
                child: Center(
                  child: Text(
                    'Encuentra las $pairs parejas\n(muy pronto)',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: playful ? PlayfulColors.outline : null,
                    ),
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
