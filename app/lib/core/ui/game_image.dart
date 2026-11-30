import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../resources/recursos.dart';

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
    // Imágenes del servidor (por ejemplo accesorios nuevos): se descargan una
    // vez y quedan guardadas en el teléfono.
    if (asset.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: asset,
        fit: fit,
        filterQuality: filterQuality,
        fadeInDuration: Duration.zero,
        placeholder: (_, _) => const SizedBox.shrink(),
        errorWidget: (_, _, _) => const SizedBox.shrink(),
      );
    }
    if (isVector(asset)) {
      return SvgPicture.asset(asset, fit: fit, semanticsLabel: semanticLabel);
    }
    return Image(
      image: Recursos.instance.imagen(asset),
      // Si todavía no se pudo descargar, no muestra nada (aparece al
      // reintentar).
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
      fit: fit,
      semanticLabel: semanticLabel,
      gaplessPlayback: true,
      filterQuality: filterQuality,
    );
  }
}
