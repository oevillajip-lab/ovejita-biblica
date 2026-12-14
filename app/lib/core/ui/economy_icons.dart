import 'package:material_ui/material_ui.dart';

import '../resources/recursos.dart';
import 'icono_juego.dart';

/// Íconos de la economía: cada uno es el dibujo único de [IconoJuego].

/// Lámpara de aceite encendida (energía para jugar).
class LamparaIcon extends StatelessWidget {
  const LamparaIcon({super.key, this.size = 24, this.lit = true});

  final double size;

  /// Apagada se ve gris (sin Lámparas).
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final image = Image(
      image: Recursos.instance.imagen('assets/juegos/objetos/lampara.png'),
      width: size,
      height: size,
      fit: BoxFit.contain,
    );
    if (lit) return image;
    return Opacity(
      opacity: 0.45,
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          0.33, 0.33, 0.33, 0, 0, //
          0.33, 0.33, 0.33, 0, 0,
          0.33, 0.33, 0.33, 0, 0,
          0, 0, 0, 1, 0,
        ]),
        child: image,
      ),
    );
  }
}

/// Espiga de trigo (alimento).
class EspigaIcon extends StatelessWidget {
  const EspigaIcon({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) =>
      IconoJuego(IconoJuego.espiga, size: size);
}

/// Moneda de talento.
class TalentoIcon extends StatelessWidget {
  const TalentoIcon({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) =>
      IconoJuego(IconoJuego.talento, size: size);
}

/// Huellita (Pasos).
class PasosIcon extends StatelessWidget {
  const PasosIcon({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) =>
      IconoJuego(IconoJuego.pasos, size: size);
}

/// Estrella de puntaje, con el dibujo del juego (contenido/…/iconos): dorada
/// si se ganó, gris si no.
class EstrellaIcon extends StatelessWidget {
  const EstrellaIcon({super.key, this.size = 24, this.ganada = true});

  final double size;
  final bool ganada;

  @override
  Widget build(BuildContext context) => IconoJuego(
    ganada ? IconoJuego.estrella : IconoJuego.estrellaApagada,
    size: size,
  );
}

/// Las 3 estrellas de una partida o una parada: [cuantas] doradas y el resto
/// grises.
class TresEstrellas extends StatelessWidget {
  const TresEstrellas(
    this.cuantas, {
    super.key,
    this.size = 24,
    this.espacio = 2,
  });

  final int cuantas;
  final double size;
  final double espacio;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < 3; i++) ...[
        if (i > 0) SizedBox(width: espacio),
        EstrellaIcon(size: size, ganada: i < cuantas),
      ],
    ],
  );
}
