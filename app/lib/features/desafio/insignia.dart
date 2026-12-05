import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/scene_text.dart';
import 'liga.dart';
import 'perla.dart';
import '../../core/interfaz/interfaz.dart';

/// Colores y tarjetas de las pantallas del modo desafío, según el diseño
/// activo (los mismos de Amigos y Misiones): niños con contorno oscuro
/// grueso, normal blanco con dorado fino. Solo la paleta del juego.
class EstiloDesafio {
  const EstiloDesafio(this.ninos);

  factory EstiloDesafio.de(BuildContext context) =>
      EstiloDesafio(AppStyleData.of(context).isPlayful);

  final bool ninos;

  Color get texto => ninos ? PlayfulColors.outline : AppColors.textPrimary;
  Color get borde => ninos ? PlayfulColors.outline : AppColors.goldSoft;
  Color get destacada => ninos
      ? Color.lerp(PlayfulColors.yellow, Colors.white, 0.78)!
      : AppColors.surface;
  Color get acento => ninos ? PlayfulColors.orange : AppColors.gold;

  /// Tarjeta como las de Misiones; [destacar] para lo que pide atención.
  BoxDecoration tarjeta({bool destacar = false}) => BoxDecoration(
    color: destacar ? destacada : Colors.white,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(
      color: destacar && !ninos ? AppColors.gold : borde,
      width: ninos ? 3 : (destacar ? 1.5 : 1),
    ),
  );

  TextStyle get nombre =>
      TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: texto);

  TextStyle get suave =>
      TextStyle(fontSize: 13, color: AppColors.textSecondary);
}

/// Insignia de una liga. Pastorcito sin división se ve apagada; en Diamante
/// lleva encima el número I, II o III.
class Insignia extends StatelessWidget {
  const Insignia(this.liga, {super.key, this.size = 72});

  final Liga liga;
  final double size;

  @override
  Widget build(BuildContext context) {
    Widget imagen = GameImage(liga.insignia);
    if (liga.sinDivision) {
      // Todavía sin división: la de bronce, apagada (como la lámpara gastada).
      imagen = Opacity(
        opacity: 0.5,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            0.33, 0.33, 0.33, 0, 0, //
            0.33, 0.33, 0.33, 0, 0,
            0.33, 0.33, 0.33, 0, 0,
            0, 0, 0, 1, 0,
          ]),
          child: imagen,
        ),
      );
    }
    final romano = liga.romano;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: imagen),
          if (romano != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: SceneText(romano, fontSize: size * 0.26),
            ),
        ],
      ),
    );
  }
}

/// Liga actual con su barra hacia la siguiente división: «¡Gana 4 partidas
/// más y subes a Pastorcito Bronce!».
class BarraLiga extends StatelessWidget {
  const BarraLiga({super.key, required this.perlas, this.subio = false});

  final int perlas;

  /// Recién subió de división con esta partida.
  final bool subio;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final liga = Liga.dePerlas(perlas);
    final siguiente = liga.siguiente;
    final faltan = liga.faltan;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: e.tarjeta(destacar: subio),
      child: Row(
        children: [
          Insignia(liga, size: 78),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subio
                      ? Interfaz.f(
                          'desafio.insignia.subiste_a',
                          '¡Subiste a {1}!',
                          [liga.nombre],
                        )
                      : liga.nombre,
                  style: e.nombre,
                ),
                const SizedBox(height: 2),
                PerlaCuenta(perlas, size: 22, color: e.texto),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: liga.progreso,
                    minHeight: 10,
                    backgroundColor: AppColors.apagado,
                    color: e.acento,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  siguiente == null || faltan == null
                      ? Interfaz.t(
                          'desafio.insignia.llegaste_a_la_liga_mas_alta',
                          '¡Llegaste a la liga más alta!',
                        )
                      : Interfaz.f(
                          'desafio.insignia.gana_mas_y_subes_a',
                          '¡Gana {1} {2} más y subes a {3}!',
                          [
                            faltan,
                            faltan == 1 ? 'partida' : 'partidas',
                            siguiente.nombre,
                          ],
                        ),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: e.texto,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
