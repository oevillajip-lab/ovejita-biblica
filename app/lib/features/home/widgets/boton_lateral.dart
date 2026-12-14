// Inicio: botón al costado de la ovejita (círculo o medallón).
part of '../home_screen.dart';

/// Botón redondo al costado de la ovejita (Armario, Gestos...).
class _SideButton extends StatelessWidget {
  const _SideButton({
    this.icon,
    this.imagen,
    required this.label,
    required this.color,
    required this.onTap,
    this.globo = 0,
    this.medallon = 0,
  }) : assert(icon != null || imagen != null);

  /// Con valor, [imagen] es un medallón con su nombre adentro: se dibuja de
  /// ese tamaño, sin círculo ni cartel.
  final double medallon;

  /// Numerito rojo (mensajes sin leer).
  final int globo;

  final IconData? icon;

  /// Dibujo del juego en lugar del ícono.
  final String? imagen;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    if (medallon > 0 && imagen != null) {
      return Semantics(
        button: true,
        label: label,
        child: BotonServidor(
          id: 'home.botones.toque_toque_medallon',
          child: GestureDetector(
            onTap: onTap,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                SizedBox(
                  width: medallon,
                  height: medallon,
                  child: GameImage(imagen!, semanticLabel: label),
                ),
                Positioned(right: 0, top: 0, child: Globo(globo)),
              ],
            ),
          ),
        ),
      );
    }
    return Semantics(
      button: true,
      label: label,
      child: BotonServidor(
        id: 'home.botones.toque_toque',
        child: GestureDetector(
          onTap: onTap,
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: playful ? color : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: playful
                            ? PlayfulColors.outline
                            : AppColors.goldSoft,
                        width: playful ? 3 : 1,
                      ),
                    ),
                    child: imagen != null
                        ? Padding(
                            padding: const EdgeInsets.all(3),
                            child: GameImage(imagen!),
                          )
                        : Icon(
                            icon,
                            color: playful ? Colors.white : AppColors.gold,
                            size: 26,
                          ),
                  ),
                  Positioned(right: -6, top: -6, child: Globo(globo)),
                ],
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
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
