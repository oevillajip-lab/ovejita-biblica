import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/profile/age_group.dart';
import 'memoria_game.dart';
import '../comun/minigame_shell.dart';
import '../../core/interfaz/interfaz.dart';

/// Memoria con todos los dibujos del juego.
///   3 a 6 años: 6 cartas · 7 a 11: 12 cartas · jóvenes y adultos: grilla
///   grande con reloj; al terminar el tiempo cuentan las parejas encontradas.
class MemoriaScreen extends StatelessWidget {
  const MemoriaScreen({super.key, this.pairs});

  /// Parejas (si el servidor lo fija); si no, según la edad.
  final int? pairs;

  @override
  Widget build(BuildContext context) {
    final age = AppScope.of(context).ageGroup;
    final (n, seconds) = switch (age) {
      AgeGroup.kids3to6 => (3, 75),
      AgeGroup.kids7to11 => (6, 90),
      AgeGroup.teens12to17 => (10, 90),
      AgeGroup.adults => (12, 90),
    };
    final count = pairs ?? n;
    return MinigameShell(
      claveAyuda: 'juego:memoria',
      title: Interfaz.t('memoria.memoria_screen.memoria', 'Memoria'),
      description: age.isKid
          ? Interfaz.t(
              'memoria.memoria_screen.da_vuelta_las_cartas_y_encuentra',
              'Da vuelta las cartas y encuentra las parejas de dibujos iguales.',
            )
          : Interfaz.f(
              'memoria.memoria_screen.encuentra_todas_las_parejas_que_puedas',
              'Encuentra todas las parejas que puedas antes de que se acabe el tiempo: {1} parejas en {2} segundos.',
              [count, seconds],
            ),
      builder: (context, onFinish) =>
          MemoriaGame(pairs: count, seconds: seconds, onFinish: onFinish),
    );
  }
}
