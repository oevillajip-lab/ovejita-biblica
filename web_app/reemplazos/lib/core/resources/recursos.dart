// Versión web de app/lib/core/resources/recursos.dart (ver web_app/LEEME.md).
//
// En el navegador no hay carpeta propia donde descargar: cada archivo se pide
// a su dirección del servidor cuando hace falta y lo guarda el navegador (su
// caché). Mismo uso que en el teléfono: el juego pide 'assets/...' y recibe
// la versión publicada.
import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../errores/errores.dart';
import 'precarga.dart';

part 'partes/piezas.dart';

/// Imágenes y archivos de armado del juego, servidos desde el servidor.
class Recursos extends ChangeNotifier {
  Recursos._();

  static final Recursos instance = Recursos._();

  static const _prefsKey = 'recursos_v1';

  Map<String, Recurso> _manifiesto = const {};
  final _manifiestoListo = Completer<void>();
  final _grupos = <String>{'base'};
  final _bajados = <String, Future<Uint8List>>{};
  bool _iniciado = false;

  final progreso = ValueNotifier(const RecursosProgreso(0, 0));

  /// En la web no se usa carpeta de pruebas; existe para igualar al teléfono.
  void usarCarpeta(String carpeta) {
    if (!_manifiestoListo.isCompleted) _manifiestoListo.complete();
  }

  /// Arranca: usa la lista guardada al instante y la actualiza del servidor.
  Future<void> iniciar() async {
    if (_iniciado) return;
    _iniciado = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final guardado = prefs.getString(_prefsKey);
      if (guardado != null) _usar(_leer(jsonDecode(guardado) as List));
      if (_manifiesto.isNotEmpty && !_manifiestoListo.isCompleted) {
        _manifiestoListo.complete();
      }
      await actualizar();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'recursos.iniciar');
    } finally {
      if (!_manifiestoListo.isCompleted) _manifiestoListo.complete();
    }
  }

  /// Vuelve a pedir la lista al servidor.
  Future<void> actualizar() async {
    final nuevo = await _traer();
    if (nuevo == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode([for (final r in nuevo) r.toJson()]),
    );
    _usar(nuevo);
  }

  /// En la web no hay descarga de fondo que retomar.
  void seguir() {}

  /// Con la lista del servidor, todo está a mano (se pide al usarse).
  bool get completo => _manifiesto.isNotEmpty;

  bool tiene(Iterable<String> claves) => _manifiesto.isNotEmpty;

  List<String> clavesDe(String grupo) => [
    for (final r in _manifiesto.values)
      if (r.grupo == grupo) r.clave,
  ];

  int bytesDe(String grupo) => _manifiesto.values
      .where((r) => r.grupo == grupo)
      .fold(0, (n, r) => n + r.bytes);

  bool grupoListo(String grupo) => clavesDe(grupo).isNotEmpty;

  void desbloquear(Iterable<String> grupos) => _grupos.addAll(grupos);

  bool esRemoto(String clave) => _manifiesto.containsKey(clave);

  bool existe(String clave) => _manifiesto.containsKey(clave);

  /// En la web no hay copias en disco; hay lo que el servidor publica.
  bool hayCopia(Iterable<String> claves) =>
      claves.every((c) => !esRemoto(c) || _manifiesto.isNotEmpty);

  /// Dirección pública de un archivo del servidor (null si no es remoto).
  String? url(String clave) => _manifiesto[clave]?.url;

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

  Future<List<String>> claves() async {
    await _manifiestoListo.future;
    return _manifiesto.keys.toList();
  }

  String? huella(String clave) => _manifiesto[clave]?.hash;

  /// Imagen de una ruta: del servidor (el navegador la guarda) o del juego.
  ImageProvider imagen(String clave) {
    final r = _manifiesto[clave];
    if (r != null) return NetworkImage(r.url);
    return RecursoImagen(clave, null);
  }

  /// Bytes de una ruta.
  Future<Uint8List> bytes(String clave, {AssetBundle? bundle}) async {
    await _manifiestoListo.future;
    final r = _manifiesto[clave];
    if (r != null) {
      return _bajados[clave] ??= _bajar(r).catchError((Object e) {
        _bajados.remove(clave);
        throw e;
      });
    }
    final pre = await Precarga.bytes(clave, bundle);
    if (pre != null) return pre;
    final data = await (bundle ?? rootBundle).load(clave);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  Future<String> texto(String clave, {AssetBundle? bundle}) async =>
      utf8.decode(await bytes(clave, bundle: bundle));

  /// En la web no hay archivo en disco: adelanta la descarga y da null.
  Future<File?> obtener(String clave) async {
    if (esRemoto(clave)) {
      try {
        await bytes(clave);
      } catch (fallo, pila) {
        Errores.anotar(fallo, pila, 'recursos.obtener($clave)');
      }
    }
    return null;
  }

  /// Los juegos web se abren desde el servidor (ver juego_web), sin carpeta.
  Future<String?> armarCarpeta(
    String grupo, {
    required String base,
    List<String> extras = const [],
    void Function(double avance)? alAvanzar,
    bool esperar = false,
  }) async => null;

  // ---------------------------------------------------------------------

  static List<Recurso> _leer(List filas) => [
    for (final f in filas)
      Recurso.fromJson(Map<String, dynamic>.from(f as Map)),
  ];

  Future<List<Recurso>?> _traer() async {
    try {
      final todos = <Recurso>[];
      const pagina = 1000;
      for (var desde = 0; ; desde += pagina) {
        final filas = await Supabase.instance.client
            .from('recursos')
            .select('clave, url, hash, bytes, grupo, orden')
            .order('clave', ascending: true)
            .range(desde, desde + pagina - 1)
            .timeout(const Duration(seconds: 15));
        todos.addAll(_leer(filas));
        if (filas.length < pagina) break;
      }
      return todos;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'recursos.traer');
      return null;
    }
  }

  void _usar(List<Recurso> lista) {
    _manifiesto = {for (final r in lista) r.clave: r};
    _bajados.clear();
    final total = lista.fold(0, (n, r) => n + r.bytes);
    progreso.value = RecursosProgreso(total, total);
    notifyListeners();
  }

  Future<Uint8List> _bajar(Recurso r) async {
    final respuesta = await http
        .get(Uri.parse(r.url))
        .timeout(const Duration(seconds: 30));
    if (respuesta.statusCode != 200) {
      throw http.ClientException(
        'HTTP ${respuesta.statusCode}',
        Uri.parse(r.url),
      );
    }
    return respuesta.bodyBytes;
  }
}
