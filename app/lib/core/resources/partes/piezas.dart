// Recursos: cada archivo, el progreso de descarga y la imagen que espera.
part of '../recursos.dart';

/// Un archivo del juego que vive en el servidor (tabla `recursos`).
class Recurso {
  const Recurso({
    required this.clave,
    required this.url,
    required this.hash,
    required this.bytes,
    required this.grupo,
    required this.orden,
  });

  /// Ruta lógica que usa el juego (por ejemplo 'assets/personajes/noe.png').
  final String clave;
  final String url;

  /// SHA-1 del archivo: con él se verifica la descarga y se nombra en el
  /// teléfono, así una versión nueva nunca se confunde con la vieja.
  final String hash;
  final int bytes;

  /// 'base' (se baja al instalar) o 'zona-N' (al desbloquear la zona N).
  final String grupo;

  /// Lo más bajo se descarga primero.
  final int orden;

  factory Recurso.fromJson(Map<String, dynamic> j) => Recurso(
    clave: j['clave'] as String,
    url: j['url'] as String,
    hash: j['hash'] as String,
    bytes: (j['bytes'] as num).toInt(),
    grupo: j['grupo'] as String,
    orden: (j['orden'] as num).toInt(),
  );

  Map<String, dynamic> toJson() => {
    'clave': clave,
    'url': url,
    'hash': hash,
    'bytes': bytes,
    'grupo': grupo,
    'orden': orden,
  };

  /// Nombre del archivo en el teléfono, con la extensión de lo que de
  /// verdad se publicó (las imágenes llegan en WebP aunque la clave diga
  /// .png).
  String get nombreLocal {
    final ruta = Uri.tryParse(url)?.path ?? clave;
    final archivo = ruta.substring(ruta.lastIndexOf('/') + 1);
    final punto = archivo.lastIndexOf('.');
    return punto < 0 ? hash : '$hash${archivo.substring(punto)}';
  }
}

/// Cuánto falta descargar.
@immutable
class RecursosProgreso {
  const RecursosProgreso(this.listos, this.total);

  final int listos;
  final int total;

  bool get completo => listos >= total;
  double get fraccion => total == 0 ? 1 : (listos / total).clamp(0.0, 1.0);
}

/// Imagen que se resuelve cuando el recurso está disponible: del teléfono,
/// recién descargada o, si no es del servidor, del APK.
@immutable
class RecursoImagen extends ImageProvider<RecursoImagen> {
  const RecursoImagen(this.clave, this.hash);

  final String clave;

  /// Versión conocida al crearla: si cambia, es otra imagen.
  final String? hash;

  @override
  Future<RecursoImagen> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    RecursoImagen key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(
    codec: _cargar(decode),
    scale: 1,
    debugLabel: clave,
  );

  Future<ui.Codec> _cargar(ImageDecoderCallback decode) async {
    Uint8List datos;
    try {
      datos = await Recursos.instance.bytes(clave);
    } catch (fallo, pila) {
      // Un dibujo que el servidor nombró mal o renombró no puede romper la
      // pantalla: queda un hueco y el faltante se anota para arreglarlo en
      // el contenido (los textos y los JSON sí siguen fallando fuerte).
      Errores.anotar(fallo, pila, 'recursos.imagen($clave)');
      datos = _vacia;
    }
    return decode(await ui.ImmutableBuffer.fromUint8List(datos));
  }

  /// PNG de 1×1 transparente: el hueco que se dibuja si falta el archivo.
  static final Uint8List _vacia = Uint8List.fromList(const [
    137, 80, 78, 71, 13, 10, 26, 10, //
    0, 0, 0, 13, 73, 72, 68, 82,
    0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137,
    0, 0, 0, 10, 73, 68, 65, 84,
    120, 156, 99, 0, 1, 0, 0, 5, 0, 1, 13, 10, 45, 180,
    0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130,
  ]);

  @override
  bool operator ==(Object other) =>
      other is RecursoImagen && other.clave == clave && other.hash == hash;

  @override
  int get hashCode => Object.hash(clave, hash);
}
