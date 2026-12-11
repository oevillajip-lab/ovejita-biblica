import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import '../../core/errores/errores.dart';

/// Entrega los archivos de los juegos web al visor desde el mismo teléfono,
/// por http://127.0.0.1 (solo adentro del teléfono, nada sale a internet).
///
/// Abiertos como archivos (file://), el visor no deja que la placa de video
/// use sus dibujos y los juegos dibujan con el procesador: andan pesados en
/// los teléfonos baratos. Servidos así, el juego y sus dibujos vienen del
/// mismo lugar y el visor los dibuja con la placa de video.
///
/// Cerrado hacia afuera: escucha solo en 127.0.0.1, en un puerto al azar,
/// y cada dirección lleva una clave al azar; solo entrega archivos de las
/// carpetas de juegos registradas (nunca fuera de ellas).
class ServidorJuegos {
  ServidorJuegos._();

  static final instancia = ServidorJuegos._();

  HttpServer? _servidor;
  Future<HttpServer?>? _abriendo;
  late final String _clave = _claveAlAzar();

  /// Carpetas servidas: id del juego → carpeta en el teléfono.
  final Map<String, Directory> _carpetas = {};

  static String _claveAlAzar() {
    final r = math.Random.secure();
    const letras = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return List.generate(24, (_) => letras[r.nextInt(letras.length)]).join();
  }

  /// Dirección del index.html del juego [id] servido desde [carpeta]; null
  /// si no se pudo abrir el servidor (el juego se abre como archivo).
  Future<Uri?> direccion(String id, String carpeta) async {
    final s = await _abrir();
    if (s == null) return null;
    _carpetas[id] = Directory(carpeta);
    return Uri.parse('http://127.0.0.1:${s.port}/$_clave/$id/index.html');
  }

  /// ¿La dirección es de este servidor? (el visor solo navega por acá).
  bool esPropia(String url) {
    final s = _servidor;
    return s != null && url.startsWith('http://127.0.0.1:${s.port}/$_clave/');
  }

  Future<HttpServer?> _abrir() {
    final s = _servidor;
    if (s != null) return Future.value(s);
    return _abriendo ??= () async {
      try {
        final nuevo = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        nuevo.listen(
          _atender,
          onError: (Object fallo, StackTrace pila) {
            Errores.anotar(fallo, pila, 'servidor_juegos.escuchar');
          },
        );
        return _servidor = nuevo;
      } catch (fallo, pila) {
        Errores.anotar(fallo, pila, 'servidor_juegos.abrir');
        return null;
      } finally {
        _abriendo = null;
      }
    }();
  }

  Future<void> _atender(HttpRequest pedido) async {
    final respuesta = pedido.response;
    var enviando = false;
    try {
      final partes = pedido.uri.pathSegments;
      final carpeta = partes.length >= 3 && partes[0] == _clave
          ? _carpetas[partes[1]]
          : null;
      if (carpeta == null || pedido.method != 'GET') {
        respuesta.statusCode = HttpStatus.notFound;
        return;
      }
      final base = carpeta.absolute.path;
      final ruta = File([base, ...partes.skip(2)].join(Platform.pathSeparator))
          .absolute
          .path;
      // Nunca fuera de la carpeta del juego (ni con «..»).
      final dentro =
          !partes.skip(2).any((p) => p == '..' || p.isEmpty) &&
          ruta.startsWith(base);
      final archivo = File(ruta);
      if (!dentro || !await archivo.exists()) {
        respuesta.statusCode = HttpStatus.notFound;
        return;
      }
      respuesta.headers
        ..contentType = _tipo(ruta)
        ..set(HttpHeaders.cacheControlHeader, 'no-cache');
      enviando = true;
      await respuesta.addStream(archivo.openRead());
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'servidor_juegos.atender');
      // Si ya empezó a mandar el archivo, el estado no se puede cambiar.
      if (!enviando) respuesta.statusCode = HttpStatus.internalServerError;
    } finally {
      await respuesta.close();
    }
  }

  static ContentType _tipo(String ruta) {
    final ext = ruta.split('.').last.toLowerCase();
    return switch (ext) {
      'html' => ContentType.html,
      'js' => ContentType('text', 'javascript', charset: 'utf-8'),
      'json' => ContentType.json,
      'css' => ContentType('text', 'css', charset: 'utf-8'),
      'png' => ContentType('image', 'png'),
      'jpg' || 'jpeg' => ContentType('image', 'jpeg'),
      'webp' => ContentType('image', 'webp'),
      'svg' => ContentType('image', 'svg+xml'),
      'ogg' => ContentType('audio', 'ogg'),
      'mp3' => ContentType('audio', 'mpeg'),
      _ => ContentType.binary,
    };
  }
}
