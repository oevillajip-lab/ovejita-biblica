import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../resources/recursos.dart';
import 'aviso_conexion.dart';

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
        errorWidget: (_, _, _) => const _SinDescargar(),
      );
    }
    if (isVector(asset)) {
      return SvgPicture.asset(asset, fit: fit, semanticsLabel: semanticLabel);
    }
    return Image(
      image: Recursos.instance.imagen(asset),
      // Si todavía no se pudo descargar (sin conexión), muestra la nubecita
      // de sin conexión; la imagen aparece al reintentar con internet.
      errorBuilder: (_, _, _) => const _SinDescargar(),
      fit: fit,
      semanticLabel: semanticLabel,
      gaplessPlayback: true,
      filterQuality: filterQuality,
    );
  }
}

/// Lugar de una imagen que no se llegó a descargar: el dibujo de sin
/// conexión del juego, del tamaño que haya.
class _SinDescargar extends StatelessWidget {
  const _SinDescargar();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final lado = [
          c.maxWidth,
          c.maxHeight,
        ].where((v) => v.isFinite).fold<double>(96, math.min);
        return Center(
          child: SinConexionDibujo(size: (lado * 0.6).clamp(16, 96)),
        );
      },
    );
  }
}
