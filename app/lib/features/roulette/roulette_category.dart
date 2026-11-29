import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_style.dart';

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

  static const all = [
    RouletteCategory(
      'antiguo',
      'Antiguo Testamento',
      'Antiguo',
      PlayfulColors.orange,
      Icons.landscape_rounded,
    ),
    RouletteCategory(
      'nuevo',
      'Nuevo Testamento',
      'Nuevo',
      PlayfulColors.blue,
      Icons.wb_sunny_rounded,
    ),
    RouletteCategory(
      'personajes',
      'Personajes',
      'Personajes',
      PlayfulColors.purple,
      Icons.person_rounded,
    ),
    RouletteCategory(
      'milagros',
      'Milagros',
      'Milagros',
      PlayfulColors.green,
      Icons.auto_awesome_rounded,
    ),
    RouletteCategory(
      'libros',
      'Libros y datos',
      'Libros',
      PlayfulColors.red,
      Icons.menu_book_rounded,
    ),
  ];
}
