import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_style.dart';
import '../../core/ui/glifo.dart';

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
  final Glifo icon;

  static const all = [
    RouletteCategory(
      'antiguo',
      'Antiguo Testamento',
      'Antiguo',
      PlayfulColors.orange,
      Glifo.paisaje,
    ),
    RouletteCategory(
      'nuevo',
      'Nuevo Testamento',
      'Nuevo',
      PlayfulColors.blue,
      Glifo.sol,
    ),
    RouletteCategory(
      'personajes',
      'Personajes',
      'Personajes',
      PlayfulColors.purple,
      Glifo.persona,
    ),
    RouletteCategory(
      'milagros',
      'Milagros',
      'Milagros',
      PlayfulColors.green,
      Glifo.brillo,
    ),
    RouletteCategory(
      'libros',
      'Libros y datos',
      'Libros',
      PlayfulColors.red,
      Glifo.biblia,
    ),
  ];
}
