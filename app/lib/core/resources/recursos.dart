import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../errores/errores.dart';
import 'precarga.dart';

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

/// Imágenes y archivos de armado del juego, servidos desde el servidor.
///
/// El juego pide cada archivo por su ruta de siempre ('assets/...'). Si está
/// en la tabla `recursos`, se usa la copia descargada en el teléfono (o se
/// descarga en ese momento); si no, se lee del APK (íconos, monedas, logo).
///
/// Al abrir el juego se descarga en segundo plano todo el grupo 'base' y los
/// grupos desbloqueados, de a uno y en orden. Lo que el servidor ya no tiene,
/// o tiene en otra versión, se borra del teléfono: no queda basura.
class Recursos extends ChangeNotifier {
  Recursos._() : _traerPrueba = null, _dirPrueba = null;

  /// Para probar la descarga: lista y carpeta propias, sin servidor.
  @visibleForTesting
  Recursos.prueba({
    required Future<List<Recurso>?> Function() traer,
    required Directory dir,
  }) : _traerPrueba = traer,
       _dirPrueba = dir;

  final Future<List<Recurso>?> Function()? _traerPrueba;
  final Directory? _dirPrueba;

  static final Recursos instance = Recursos._();

  static const _prefsKey = 'recursos_v1';

  Map<String, Recurso> _manifiesto = const {};
  final _listos = <String, File>{};
  final _bajando = <String, Future<File?>>{};
  final _grupos = <String>{'base'};
  final _manifiestoListo = Completer<void>();
  Directory? _dir;
  bool _iniciado = false;
  bool _colaActiva = false;
  final _fallidos = <String>{};
  int _reintentos = 0;
  Timer? _reintento;
  final _http = HttpClient()..connectionTimeout = const Duration(seconds: 15);

  /// Para pruebas: lee los recursos directo de una carpeta (la de
  /// contenido/recursos del repositorio), sin servidor.
  String? _carpeta;

  final progreso = ValueNotifier(const RecursosProgreso(0, 0));

  /// Para pruebas: usa la carpeta dada en lugar del servidor.
  void usarCarpeta(String carpeta) {
    _carpeta = carpeta;
    if (!_manifiestoListo.isCompleted) _manifiestoListo.complete();
  }

  /// Arranca: usa la lista guardada al instante, la actualiza desde el
  /// servidor, limpia lo viejo y empieza a descargar. Se puede llamar varias
  /// veces; solo trabaja la primera.
  Future<void> iniciar() async {
    if (_iniciado || _carpeta != null) return;
    _iniciado = true;
    try {
      _dir =
          _dirPrueba ??
          Directory(
            '${(await getApplicationSupportDirectory()).path}/recursos',
          );
      await _dir!.create(recursive: true);
      final fabrica = await _leerFabrica();
      final prefs = await SharedPreferences.getInstance();
      final guardado = prefs.getString(_prefsKey);
      if (guardado != null) {
        // Con la lista guardada ya se puede mostrar todo; la nueva llega
        // después y reemplaza lo que haya cambiado.
        _usar(_leer(jsonDecode(guardado) as List));
        if (!_manifiestoListo.isCompleted) _manifiestoListo.complete();
      } else if (fabrica.isNotEmpty) {
        // Recién instalado (aunque sea sin conexión): lo que trae el APK.
        _usar(fabrica.values.toList());
        await _desempaquetar(fabrica);
        if (!_manifiestoListo.isCompleted) _manifiestoListo.complete();
      }
      final nuevo = await _traer();
      if (nuevo != null) {
        await prefs.setString(
          _prefsKey,
          jsonEncode([for (final r in nuevo) r.toJson()]),
        );
        _usar(nuevo);
        await _limpiar();
      }
      // Lo que el servidor tiene igual a lo que trae el APK no se descarga.
      await _desempaquetar(fabrica);
    } catch (e) {
      debugPrint('Recursos: no se pudo iniciar ($e)');
    } finally {
      if (!_manifiestoListo.isCompleted) _manifiestoListo.complete();
    }
    unawaited(_cola());
  }

  /// Vuelve a pedir la lista al servidor y sigue descargando (por ejemplo,
  /// cuando vuelve la conexión).
  Future<void> actualizar() async {
    if (_carpeta != null || _dir == null) return;
    final nuevo = await _traer();
    if (nuevo != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode([for (final r in nuevo) r.toJson()]),
      );
      _usar(nuevo);
      await _limpiar();
    }
    _fallidos.clear();
    _reintentos = 0;
    unawaited(_cola());
  }

  /// Hay en el teléfono todo lo de los grupos activos (y la lista del
  /// servidor, al menos una vez).
  bool get completo =>
      _carpeta != null || (_manifiesto.isNotEmpty && progreso.value.completo);

  /// Todas estas rutas están en el teléfono (o vienen en el APK).
  bool tiene(Iterable<String> claves) =>
      _carpeta != null ||
      claves.every(
        (c) => !_manifiesto.containsKey(c) || _listos.containsKey(c),
      );

  /// Suma grupos desbloqueados (por ejemplo 'zona-3') y los descarga.
  void desbloquear(Iterable<String> grupos) {
    final antes = _grupos.length;
    _grupos.addAll(grupos);
    if (_grupos.length != antes) {
      _actualizarProgreso();
      unawaited(_cola());
    }
  }

  /// La ruta está en el servidor (y no en el APK).
  bool esRemoto(String clave) => _manifiesto.containsKey(clave);

  /// La ruta existe (en el servidor, o en la carpeta de pruebas).
  bool existe(String clave) {
    final carpeta = _carpeta;
    if (carpeta != null) return File('$carpeta/$clave').existsSync();
    return _manifiesto.containsKey(clave);
  }

  /// Tamaño natural de una imagen (lee solo el encabezado del archivo).
  Future<ui.Size> tamano(String clave) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(await bytes(clave));
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final size = ui.Size(
      descriptor.width.toDouble(),
      descriptor.height.toDouble(),
    );
    descriptor.dispose();
    buffer.dispose();
    return size;
  }

  /// Todas las rutas del servidor (por ejemplo, para elegir dibujos al azar
  /// de una carpeta).
  Future<List<String>> claves() async {
    final carpeta = _carpeta;
    if (carpeta != null) {
      final base = Directory(carpeta);
      return [
        for (final e in base.listSync(recursive: true))
          if (e is File)
            e.path.substring(base.path.length + 1).replaceAll(r'\', '/'),
      ];
    }
    await _manifiestoListo.future;
    return _manifiesto.keys.toList();
  }

  /// Imagen de una ruta: del teléfono, del servidor o del APK.
  ImageProvider imagen(String clave) {
    final carpeta = _carpeta;
    if (carpeta != null) {
      final f = File('$carpeta/$clave');
      if (f.existsSync()) return FileImage(f);
      return AssetImage(clave);
    }
    final listo = _listos[clave];
    if (listo != null) return FileImage(listo);
    return RecursoImagen(clave, _manifiesto[clave]?.hash);
  }

  /// Bytes de una ruta (espera la descarga si hace falta).
  Future<Uint8List> bytes(String clave, {AssetBundle? bundle}) async {
    final carpeta = _carpeta;
    if (carpeta != null) {
      final f = File('$carpeta/$clave');
      if (f.existsSync()) return f.readAsBytes();
    } else {
      await _manifiestoListo.future;
      if (esRemoto(clave)) {
        final f = await obtener(clave);
        if (f != null) return f.readAsBytes();
        final pre = await Precarga.bytes(clave, bundle);
        if (pre != null) return pre;
        throw StateError('Recurso sin descargar: $clave');
      }
      // Sin la lista del servidor todavía (primera vez sin conexión): lo que
      // trae el APK.
      final pre = await Precarga.bytes(clave, bundle);
      if (pre != null) return pre;
    }
    final data = await (bundle ?? rootBundle).load(clave);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  /// Texto de una ruta (por ejemplo un JSON de armado).
  Future<String> texto(String clave, {AssetBundle? bundle}) async =>
      utf8.decode(await bytes(clave, bundle: bundle));

  /// El archivo en el teléfono; si falta, lo descarga ya (antes que la cola).
  Future<File?> obtener(String clave) async {
    final listo = _listos[clave];
    if (listo != null) return listo;
    final r = _manifiesto[clave];
    final dir = _dir;
    if (r == null || dir == null) return null;
    // Bloque con llaves: si la acción devolviera el Future quitado,
    // whenComplete lo esperaría a sí mismo y nunca terminaría.
    return _bajando[clave] ??= _descargar(r, dir).whenComplete(() {
      _bajando.remove(clave);
    });
  }

  // ---------------------------------------------------------------------

  static List<Recurso> _leer(List filas) => [
    for (final f in filas)
      Recurso.fromJson(Map<String, dynamic>.from(f as Map)),
  ];

  /// Lista completa del servidor, de a páginas.
  Future<List<Recurso>?> _traer() async {
    final prueba = _traerPrueba;
    if (prueba != null) return prueba();
    try {
      final todos = <Recurso>[];
      const pagina = 1000;
      for (var desde = 0; ; desde += pagina) {
        final filas = await Supabase.instance.client
            .from('recursos')
            .select('clave, url, hash, bytes, grupo, orden')
            .order('clave', ascending: true)
            .range(desde, desde + pagina - 1)
            .timeout(const Duration(seconds: 10));
        todos.addAll(_leer(filas));
        if (filas.length < pagina) break;
      }
      return todos;
    } catch (e) {
      debugPrint('Recursos: no se pudo traer la lista ($e)');
      return null;
    }
  }

  void _usar(List<Recurso> lista) {
    _manifiesto = {for (final r in lista) r.clave: r};
    _listos.clear();
    final dir = _dir;
    if (dir != null) {
      for (final r in lista) {
        final f = File('${dir.path}/${r.nombreLocal}');
        if (f.existsSync()) _listos[r.clave] = f;
      }
    }
    _actualizarProgreso();
    notifyListeners();
  }

  /// Lo básico que trae el APK (assets/fabrica/, lo arma scripts/fabrica.py
  /// al compilar con los mismos archivos y hashes publicados).
  Future<Map<String, Recurso>> _leerFabrica() async {
    if (_traerPrueba != null) return const {};
    try {
      final lista = _leer(
        jsonDecode(
          await rootBundle.loadString('assets/fabrica/manifiesto.json'),
        ) as List,
      );
      return {for (final r in lista) r.clave: r};
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'recursos.fabrica');
      return const {};
    }
  }

  /// Pasa al teléfono los archivos del APK cuyo hash es el mismo que el del
  /// servidor (si el servidor lo cambió, se baja el nuevo).
  Future<void> _desempaquetar(Map<String, Recurso> fabrica) async {
    final dir = _dir;
    if (dir == null || fabrica.isEmpty) return;
    var cambio = false;
    for (final r in _manifiesto.values) {
      if (_listos.containsKey(r.clave) || fabrica[r.clave]?.hash != r.hash) {
        continue;
      }
      try {
        final data = await rootBundle.load('assets/fabrica/${r.nombreLocal}');
        final f = File('${dir.path}/${r.nombreLocal}');
        await f.writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          flush: true,
        );
        _listos[r.clave] = f;
        cambio = true;
      } catch (fallo, pila) {
        // Si no está en el APK, se baja del servidor como siempre.
        Errores.anotar(fallo, pila, 'recursos.desempaquetar');
      }
    }
    if (cambio) {
      _actualizarProgreso();
      notifyListeners();
    }
  }

  /// Borra del teléfono lo que el servidor ya no tiene (o tiene en otra
  /// versión) y las descargas que quedaron a medias.
  Future<void> _limpiar() async {
    final dir = _dir;
    if (dir == null) return;
    final vigentes = {for (final r in _manifiesto.values) r.nombreLocal};
    await for (final e in dir.list()) {
      final nombre = e.uri.pathSegments.last;
      if (e is File && !vigentes.contains(nombre)) {
        try {
          await e.delete();
        } catch (fallo, pila) {
          Errores.anotar(fallo, pila, 'recursos.limpiar');
        }
      }
    }
  }

  Iterable<Recurso> get _deseados =>
      _manifiesto.values.where((r) => _grupos.contains(r.grupo));

  void _actualizarProgreso() {
    var total = 0;
    var listos = 0;
    for (final r in _deseados) {
      total += r.bytes;
      if (_listos.containsKey(r.clave)) listos += r.bytes;
    }
    progreso.value = RecursosProgreso(listos, total);
  }

  /// Cuántos archivos se bajan a la vez (bajar de a uno hacía la primera
  /// descarga muy lenta: cientos de archivos chicos, uno detrás de otro).
  static const _simultaneas = 6;

  /// Descarga lo que falta de los grupos activos, varios a la vez y
  /// empezando por lo más importante (orden). Lo que falla se reintenta más
  /// tarde, sin frenar al resto.
  Future<void> _cola() async {
    if (_colaActiva || _dir == null) return;
    _colaActiva = true;
    var fallaron = false;
    try {
      while (true) {
        final faltan =
            _deseados
                .where(
                  (r) =>
                      !_listos.containsKey(r.clave) &&
                      !_fallidos.contains(r.clave),
                )
                .toList()
              ..sort((a, b) => a.orden.compareTo(b.orden));
        if (faltan.isEmpty) break;
        var siguiente = 0;
        Future<void> trabajador() async {
          while (siguiente < faltan.length) {
            final r = faltan[siguiente++];
            if (await obtener(r.clave) == null) {
              _fallidos.add(r.clave);
              fallaron = true;
            }
          }
        }

        await Future.wait([
          for (var i = 0; i < _simultaneas; i++) trabajador(),
        ]);
      }
    } finally {
      _colaActiva = false;
    }
    if (fallaron && _reintentos < 5) {
      _reintentos++;
      _reintento?.cancel();
      _reintento = Timer(Duration(seconds: 10 * _reintentos), () {
        _fallidos.clear();
        unawaited(_cola());
      });
    }
  }

  Future<File?> _descargar(Recurso r, Directory dir) async {
    final destino = File('${dir.path}/${r.nombreLocal}');
    final parcial = File('${destino.path}.parte');
    try {
      final pedido = await _http.getUrl(Uri.parse(r.url));
      final respuesta = await pedido.close().timeout(
        const Duration(seconds: 30),
      );
      if (respuesta.statusCode != 200) {
        await respuesta.drain<void>();
        throw HttpException('HTTP ${respuesta.statusCode}', uri: pedido.uri);
      }
      // Si se corta internet a mitad de la descarga, se da por fallida al
      // minuto en vez de quedar esperando para siempre.
      final datos = await consolidateHttpClientResponseBytes(respuesta)
          .timeout(const Duration(seconds: 60));
      if (sha1.convert(datos).toString() != r.hash) {
        throw StateError('El archivo no coincide con su firma');
      }
      await parcial.writeAsBytes(datos, flush: true);
      await parcial.rename(destino.path);
      _listos[r.clave] = destino;
      _actualizarProgreso();
      notifyListeners();
      return destino;
    } catch (e) {
      debugPrint('Recursos: falló ${r.clave} ($e)');
      if (parcial.existsSync()) {
        try {
          await parcial.delete();
        } catch (fallo, pila) {
          Errores.anotar(fallo, pila, 'recursos.descargar');
        }
      }
      return null;
    }
  }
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
    final datos = await Recursos.instance.bytes(clave);
    return decode(await ui.ImmutableBuffer.fromUint8List(datos));
  }

  @override
  bool operator ==(Object other) =>
      other is RecursoImagen && other.clave == clave && other.hash == hash;

  @override
  int get hashCode => Object.hash(clave, hash);
}
