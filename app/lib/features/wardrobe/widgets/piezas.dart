// Piezas del armario: cada accesorio y la invitación al primer estante.
part of '../wardrobe_screen.dart';

/// «¿Quieres mostrar tus tesoros?»: invita a conseguir el primer estante.
class _SugerirEstante extends StatelessWidget {
  const _SugerirEstante({required this.onTienda});

  final VoidCallback onTienda;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
    padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF1D2),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            Interfaz.t(
              'wardrobe.piezas.quieres_mostrar_tus_tesoros_a_tus',
              '¿Sin estante todavía? Consigue uno en la tienda.',
            ),
            style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
          ),
        ),
        BotonServidor(
          id: 'wardrobe.piezas.ir_a_la_tienda',
          child: TextButton(
            onPressed: onTienda,
            child: Text(
              Interfaz.t('wardrobe.piezas.ir_a_la_tienda_2', 'Ir a la tienda'),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.item,
    required this.selected,
    required this.count,
    required this.onTap,
    required this.onLongPress,
  });

  final VoidCallback onLongPress;
  final Accessory item;
  final bool selected;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final precio = item.precio;
    return Semantics(
      button: true,
      selected: selected,
      label: item.name,
      child: BotonServidor(
        id: 'wardrobe.piezas.toque_x_count',
        child: GestureDetector(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFFFFF3C4)
                  : const Color(0xFFF7F4EE),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected
                    ? PlayfulColors.orange
                    : const Color(0xFFE3DED3),
                width: selected ? 3 : 1.5,
              ),
            ),
            child: Column(
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Bloqueado: se ve apagado con su candado, para saber
                      // que existe (al tocarlo dice cómo se consigue).
                      Opacity(
                        opacity: count > 0 ? 1 : 0.35,
                        child: GameImage(item.icono),
                      ),
                      // Se compra: la monedita y su precio. Si no, el
                      // candado (se gana jugando).
                      if (count <= 0 && precio != null)
                        Align(
                          alignment: Alignment.topLeft,
                          child: _Precio(precio: precio),
                        )
                      else if (count <= 0)
                        Align(
                          alignment: Alignment.topLeft,
                          child: Icon(
                            Icons.lock_rounded,
                            color: AppColors.textPrimary,
                            size: 20,
                          ),
                        ),
                      if (count > 1)
                        Align(
                          alignment: Alignment.topRight,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: PlayfulColors.orange,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'x$count',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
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

/// Monedita y precio sobre un objeto que se compra en la tienda.
class _Precio extends StatelessWidget {
  const _Precio({required this.precio});

  final int precio;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(3, 2, 7, 2),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: PlayfulColors.yellow, width: 1.5),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const TalentoIcon(size: 16),
        const SizedBox(width: 3),
        Text(
          '$precio',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    ),
  );
}
