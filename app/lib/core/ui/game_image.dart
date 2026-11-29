import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Imagen del juego que acepta raster (PNG, JPG, WEBP) o vector (SVG).
///
/// Todas las ilustraciones pasan por aquí, así que para cambiar una imagen
/// por su versión vectorial basta con poner el archivo .svg y cambiar la
/// ruta en su JSON (mapa, personaje, etc.): el código no cambia.
/// Los .eps no se pueden mostrar en el teléfono: se exportan antes a .svg.
class GameImage extends StatelessWidget {
  const GameImage(
    this.asset, {
    super.key,
    this.fit = BoxFit.contain,
    this.semanticLabel,
    this.filterQuality = FilterQuality.medium,
  });

  final String asset;
  final BoxFit fit;
  final String? semanticLabel;
  final FilterQuality filterQuality;

  static bool isVector(String asset) => asset.toLowerCase().endsWith('.svg');

  @override
  Widget build(BuildContext context) {
    if (isVector(asset)) {
      return SvgPicture.asset(asset, fit: fit, semanticsLabel: semanticLabel);
    }
    return Image.asset(
      asset,
      fit: fit,
      semanticLabel: semanticLabel,
      gaplessPlayback: true,
      filterQuality: filterQuality,
    );
  }
}
