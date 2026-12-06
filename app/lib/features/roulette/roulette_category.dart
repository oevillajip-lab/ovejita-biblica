import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_style.dart';
import '../../core/interfaz/interfaz.dart';

/// Categorías de la ruleta. El id coincide con `trivia_questions.category`.
class RouletteCategory {
  const RouletteCategory(
    this.id,
    this.name,
    this.shortName,
    this.color,
    this.icon,
  );

  final String id;
  final String name;
  final String shortName;
  final Color color;
  final IconData icon;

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
      Icons.landscape_rounded,
    ),
    RouletteCategory(
      'nuevo',
      Interfaz.t(
        'roulette.roulette_category.nuevo_testamento',
        'Nuevo Testamento',
      ),
      Interfaz.t('roulette.roulette_category.nuevo', 'Nuevo'),
      PlayfulColors.blue,
      Icons.wb_sunny_rounded,
    ),
    RouletteCategory(
      'personajes',
      Interfaz.t('roulette.roulette_category.personajes', 'Personajes'),
      Interfaz.t('roulette.roulette_category.personajes_2', 'Personajes'),
      PlayfulColors.purple,
      Icons.person_rounded,
    ),
    RouletteCategory(
      'milagros',
      Interfaz.t('roulette.roulette_category.milagros', 'Milagros'),
      Interfaz.t('roulette.roulette_category.milagros_2', 'Milagros'),
      PlayfulColors.green,
      Icons.auto_awesome_rounded,
    ),
    RouletteCategory(
      'libros',
      Interfaz.t('roulette.roulette_category.libros_y_datos', 'Libros y datos'),
      Interfaz.t('roulette.roulette_category.libros', 'Libros'),
      PlayfulColors.red,
      Icons.menu_book_rounded,
    ),
  ];
}
