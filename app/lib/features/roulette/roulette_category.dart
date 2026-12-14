import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_style.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/ui/icono_juego.dart';

/// Categorías de la ruleta. El id coincide con `trivia_questions.category`.
class RouletteCategory {
  const RouletteCategory(
    this.id,
    this.name,
    this.shortName,
    this.color,
    this.iconoId,
  );

  final String id;
  final String name;
  final String shortName;
  final Color color;

  /// Dibujo de la categoría (id de `IconoJuego`).
  final String iconoId;

  /// El dibujo de la categoría; apagado cuando todavía no se ganó.
  Widget icono(double size, {bool apagado = false}) {
    final dibujo = IconoJuego(iconoId, size: size);
    return apagado ? Opacity(opacity: 0.5, child: dibujo) : dibujo;
  }

  /// Getter y no `static final`: un `static final` se calcula una sola
  /// vez y queda cacheado, así que el servidor no podría cambiar estos
  /// nombres hasta reabrir la app.
  static List<RouletteCategory> get all => [
    RouletteCategory(
      'antiguo',
      Interfaz.t(
        'roulette.roulette_category.antiguo_testamento',
        'Antiguo Testamento',
      ),
      Interfaz.t('roulette.roulette_category.antiguo', 'Antiguo'),
      PlayfulColors.orange,
      IconoJuego.ruletaAntiguo,
    ),
    RouletteCategory(
      'nuevo',
      Interfaz.t(
        'roulette.roulette_category.nuevo_testamento',
        'Nuevo Testamento',
      ),
      Interfaz.t('roulette.roulette_category.nuevo', 'Nuevo'),
      PlayfulColors.blue,
      IconoJuego.ruletaNuevo,
    ),
    RouletteCategory(
      'personajes',
      Interfaz.t('roulette.roulette_category.personajes', 'Personajes'),
      Interfaz.t('roulette.roulette_category.personajes_2', 'Personajes'),
      PlayfulColors.purple,
      IconoJuego.ruletaPersonajes,
    ),
    RouletteCategory(
      'milagros',
      Interfaz.t('roulette.roulette_category.milagros', 'Milagros'),
      Interfaz.t('roulette.roulette_category.milagros_2', 'Milagros'),
      PlayfulColors.green,
      IconoJuego.ruletaMilagros,
    ),
    RouletteCategory(
      'libros',
      Interfaz.t('roulette.roulette_category.libros_y_datos', 'Libros y datos'),
      Interfaz.t('roulette.roulette_category.libros', 'Libros'),
      PlayfulColors.red,
      IconoJuego.ruletaLibros,
    ),
  ];
}
