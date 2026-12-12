// Aventura: estrellas de cada mundo y lo que cuesta abrir el siguiente.
part of '../adventure_screen.dart';

/// Total de estrellas del mundo: la estrella del juego y «14/18».
class _TotalEstrellas extends StatelessWidget {
  const _TotalEstrellas({
    required this.ganadas,
    required this.posibles,
    this.size = 18,
  });

  final int ganadas;
  final int posibles;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      EstrellaIcon(size: size),
      const SizedBox(width: 4),
      Text(
        Interfaz.f('adventure.precio.de', '{1}/{2}', [ganadas, posibles]),
        maxLines: 1,
        style: TextStyle(
          fontSize: size * 0.85,
          fontWeight: FontWeight.w800,
          color: AppColors.textPrimary,
        ),
      ),
    ],
  );
}

/// El cartel de abrir mundo, en dibujos: tus estrellas y las tres filas
/// (★★★ gratis, ★★ un precio, ★ otro), con la que te toca marcada.
class _TablaPrecio extends StatelessWidget {
  const _TablaPrecio({required this.precio});

  final PrecioMundo precio;

  @override
  Widget build(BuildContext context) {
    Widget fila(int estrellas, Widget premio) {
      final toca = precio.fila == estrellas;
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: toca ? const Color(0xFFFFF0B3) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: toca ? PlayfulColors.outline : Colors.transparent,
            width: 2.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TresEstrellas(estrellas, size: 26),
            const SizedBox(width: 14),
            premio,
          ],
        ),
      );
    }

    Widget talentos(int n) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const TalentoIcon(size: 26),
        const SizedBox(width: 4),
        Text(
          '$n',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TotalEstrellas(
            ganadas: precio.estrellas,
            posibles: precio.posibles,
            size: 34,
          ),
          const SizedBox(height: 8),
          fila(
            3,
            Text(
              Interfaz.t('adventure.precio.gratis', '¡Gratis!'),
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: PlayfulColors.green,
              ),
            ),
          ),
          fila(2, talentos(precio.precioMedio)),
          fila(1, talentos(precio.precioAlto)),
        ],
      ),
    );
  }
}
