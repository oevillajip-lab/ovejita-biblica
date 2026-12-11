part of '../minigame_shell.dart';

/// La tarjeta blanca de la entrada y del resultado.
class _Card extends StatelessWidget {
  const _Card({required this.child, required this.playful});

  final Widget child;
  final bool playful;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(
        color: playful ? PlayfulColors.outline : AppColors.goldSoft,
        width: playful ? 3 : 1,
      ),
    ),
    child: child,
  );
}

/// Tamaño de la mascota de la entrada y del resultado: una parte del ancho,
/// sin pasar de la mitad del alto (acostado, si no, no entra el botón).
double _medidaMascota(BoxConstraints box, double parte) =>
    math.min(box.maxWidth * parte, box.maxHeight * 0.4);

/// La pantalla está acostada (más ancha que alta).
bool _acostado(BoxConstraints box) => box.maxWidth > box.maxHeight * 1.2;
