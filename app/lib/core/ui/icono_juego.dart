import 'package:material_ui/material_ui.dart';

import '../theme/app_style.dart';
import 'game_image.dart';

/// Los dibujos únicos del juego (`contenido/recursos/assets/iconos/ID.png`).
///
/// Cada cosa (talento, espiga, estrella, corazón, reloj...) tiene UN solo
/// dibujo, el mismo en la app y en todos los juegos: nunca un ícono de
/// Android, un emoji ni un símbolo de texto. Cambiar el archivo lo cambia en
/// todos lados, sin compilar. Ver docs/iconos.md.
class IconoJuego extends StatelessWidget {
  const IconoJuego(
    this.id, {
    super.key,
    this.size = 24,
    this.etiqueta,
    this.conFondo = false,
  });

  /// Nombre del dibujo, sin carpeta ni extensión.
  final String id;

  /// Ancho y alto.
  final double size;

  /// Lo que lee el lector de pantalla (null: es decorativo).
  final String? etiqueta;

  /// Sobre un redondel blanco con contorno, para que se vea sobre colores
  /// fuertes (un check verde sobre verde no se ve).
  final bool conFondo;

  static const talento = 'talento';
  static const espiga = 'espiga';
  static const perla = 'perla';
  static const estrella = 'estrella';
  static const estrellaApagada = 'estrella-apagada';
  static const reloj = 'reloj';
  static const corazon = 'corazon';
  static const corazonVacio = 'corazon-vacio';
  static const pasos = 'pasos';
  static const mana = 'mana';
  static const copa = 'copa';
  static const candado = 'candado';
  static const racha = 'racha';
  static const semilla = 'semilla';
  static const check = 'check';
  static const cruz = 'cruz';
  static const destello = 'destello';
  static const femenino = 'femenino';
  static const masculino = 'masculino';
  static const intercambiar = 'intercambiar';
  static const ruletaAntiguo = 'ruleta-antiguo';
  static const ruletaNuevo = 'ruleta-nuevo';
  static const ruletaPersonajes = 'ruleta-personajes';
  static const ruletaMilagros = 'ruleta-milagros';
  static const ruletaLibros = 'ruleta-libros';

  /// Ruta del dibujo.
  static String ruta(String id) => 'assets/iconos/$id.png';

  @override
  Widget build(BuildContext context) {
    final dibujo = SizedBox.square(
      dimension: conFondo ? size * 0.72 : size,
      child: GameImage(
        ruta(id),
        semanticLabel: etiqueta,
        filterQuality: FilterQuality.high,
      ),
    );
    if (!conFondo) return dibujo;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: PlayfulColors.outline, width: 2),
      ),
      child: dibujo,
    );
  }
}
