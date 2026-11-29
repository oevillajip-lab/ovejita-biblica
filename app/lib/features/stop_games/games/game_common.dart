import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_style.dart';

/// Ruta de un dibujo de los juegos: "animales/leon" → assets/juegos/animales/leon.png.
String gameAsset(String key) =>
    key.startsWith('assets/') ? key : 'assets/juegos/$key.png';

/// Se llama al terminar un juego con las estrellas ganadas (1 a 3).
typedef GameFinished = void Function(int stars);

/// Cartel con la consigna del juego, arriba de la pantalla.
class GamePrompt extends StatelessWidget {
  const GamePrompt(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Fila de corazones (vidas).
class HeartsRow extends StatelessWidget {
  const HeartsRow({super.key, required this.left, this.total = 3});

  final int left;
  final int total;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < total; i++)
        Icon(
          i < left ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          color: const Color(0xFFE53935),
          size: 24,
        ),
    ],
  );
}
