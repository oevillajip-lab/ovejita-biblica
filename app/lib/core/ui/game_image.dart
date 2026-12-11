import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../interfaz/boton_servidor.dart';
import '../interfaz/interfaz.dart';
import '../resources/recursos.dart';
import 'aviso_conexion.dart';

/// Ruta del dibujo de un juego (portada): relativa a assets/juegos/, o
/// entera si ya empieza con assets/.
String rutaDeJuego(String dibujo) =>
    dibujo.startsWith('assets/') ? dibujo : 'assets/juegos/$dibujo';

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
    this.sinServidor = false,
    this.alignment = Alignment.center,
  });

  /// Dónde se apoya el dibujo dentro de su lugar (por ejemplo abajo, para
  /// que un obstáculo quede sobre el suelo y no flotando).
  final Alignment alignment;

  /// No aplica lo que el servidor cambia de este dibujo (ya lo aplicó
  /// quien lo dibuja).
  final bool sinServidor;

  final String asset;
  final BoxFit fit;
  final String? semanticLabel;
  final FilterQuality filterQuality;

  static bool isVector(String asset) => asset.toLowerCase().endsWith('.svg');

  @override
  Widget build(BuildContext context) {
    // El servidor puede cambiar este dibujo en todo el juego: por otro,
    // más grande, que lata, que lleve a algún lado al tocarlo...
    final servidor = sinServidor ? null : Interfaz.imagen(asset);
    if (servidor != null) {
      return piezaServidor(
        context,
        servidor,
        GameImage(
          servidor.imagen ?? asset,
          fit: fit,
          semanticLabel: semanticLabel,
          filterQuality: filterQuality,
          sinServidor: true,
          alignment: alignment,
        ),
        conImagen: false,
      );
    }
    // Imágenes del servidor (por ejemplo accesorios nuevos): se descargan una
    // vez y quedan guardadas en el teléfono.
    if (asset.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: asset,
        fit: fit,
        alignment: alignment,
        filterQuality: filterQuality,
        fadeInDuration: Duration.zero,
        placeholder: (_, _) => const _Cargando(),
        errorWidget: (_, _, _) => const _SinDescargar(),
      );
    }
    if (isVector(asset)) {
      return SvgPicture.asset(
        asset,
        fit: fit,
        alignment: alignment,
        semanticsLabel: semanticLabel,
      );
    }
    return Image(
      image: Recursos.instance.imagen(asset),
      // Si todavía no se pudo descargar (sin conexión), muestra la nubecita
      // de sin conexión; la imagen aparece al reintentar con internet.
      errorBuilder: (_, _, _) => const _SinDescargar(),
      fit: fit,
      alignment: alignment,
      semanticLabel: semanticLabel,
      gaplessPlayback: true,
      filterQuality: filterQuality,
      // Mientras llega (se baja de fondo), un circulito en su lugar.
      frameBuilder: (context, child, frame, sincronica) =>
          frame != null || sincronica ? child : const _Cargando(),
    );
  }
}

/// Lugar de una imagen que se está bajando.
class _Cargando extends StatelessWidget {
  const _Cargando();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final lado = [
        c.maxWidth,
        c.maxHeight,
      ].where((v) => v.isFinite).fold<double>(48, math.min);
      final d = (lado * 0.35).clamp(12.0, 32.0);
      return Center(
        child: SizedBox(
          width: d,
          height: d,
          child: const CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    },
  );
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
