// Aventura: marcas de las paradas y de las misiones secretas.
part of '../adventure_screen.dart';

enum _StopStatus { done, current, locked }

class _StopMarker extends StatelessWidget {
  const _StopMarker({
    required this.stop,
    required this.number,
    required this.status,
    required this.left,
    required this.top,
    required this.size,
    required this.onTap,
    this.estrellas = 0,
    this.dibujo = const EstrellasParada(),
  });

  /// Tamaño y lugar de las estrellas (de mapa.json).
  final EstrellasParada dibujo;

  /// Estrellas ganadas en la parada (se dibujan debajo si está hecha).
  final int estrellas;
  final MapStop stop;
  final int number;
  final _StopStatus status;
  final double left;
  final double top;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Widget child) = switch (status) {
      _StopStatus.done => (
        PlayfulColors.green,
        Icon(Icons.check_rounded, color: Colors.white, size: size * 0.55),
      ),
      _StopStatus.current => (
        PlayfulColors.yellow,
        Text(
          '$number',
          style: TextStyle(
            fontSize: size * 0.4,
            fontWeight: FontWeight.w800,
            color: PlayfulColors.outline,
          ),
        ),
      ),
      _StopStatus.locked => (
        const Color(0xFFE3DED3),
        Icon(
          Icons.lock_rounded,
          color: const Color(0xFF6F6A60),
          size: size * 0.4,
        ),
      ),
    };
    return Positioned(
      left: left,
      top: top,
      width: size,
      height: size,
      child: Semantics(
        button: true,
        label: Interfaz.f('adventure.paradas.parada', 'Parada {1}: {2}', [
          number,
          stop.title,
        ]),
        child: BotonServidor(
          id: 'adventure.paradas.toque_toque',
          child: GestureDetector(
            onTap: onTap,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: bg,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: PlayfulColors.outline,
                        width: 3.5,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x55000000),
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: child,
                  ),
                ),
                // Hecha: sus 3 estrellas, apoyadas en el borde de abajo.
                if (status == _StopStatus.done && dibujo.ver)
                  Positioned(
                    left: -size * dibujo.ancho,
                    right: -size * dibujo.ancho,
                    bottom: -size * dibujo.abajo,
                    child: FittedBox(
                      child: TresEstrellas(
                        estrellas,
                        size: size * dibujo.tamano,
                        espacio: 0,
                      ),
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

/// Misión secreta sobre el mapa de la zona: un «!» que salta.
class _MarcaSecreta extends StatelessWidget {
  const _MarcaSecreta({
    required this.mision,
    required this.x,
    required this.y,
    required this.size,
    required this.bob,
    required this.onTap,
  });

  final MisionSecreta mision;
  final double x;
  final double y;
  final double size;
  final Animation<double> bob;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: bob,
    builder: (context, child) => Positioned(
      left: x - size / 2,
      top: y - size / 2 - bob.value * 10,
      width: size,
      height: size,
      child: child!,
    ),
    child: Semantics(
      button: true,
      label: Interfaz.f(
        'adventure.paradas.mision_secreta',
        'Misión secreta: {1}',
        [mision.titulo],
      ),
      child: BotonServidor(
        id: 'adventure.paradas.toque_toque_2',
        child: GestureDetector(
          onTap: onTap,
          child: FittedBox(child: GloboAviso(GloboAviso.alerta, alto: size)),
        ),
      ),
    ),
  );
}
