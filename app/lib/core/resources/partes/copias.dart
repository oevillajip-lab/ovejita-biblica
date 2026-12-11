// Recursos: la última copia de cada archivo que hay en el teléfono. Cuando
// el servidor publica una versión nueva, la anterior no se borra hasta tener
// la nueva: sin internet o con señal mala se sigue usando la que había.
part of '../recursos.dart';

extension RecursosCopias on Recursos {
  static const _clave = 'recursos_copias_v1';

  /// La copia que hay en el teléfono (la versión de ahora o la anterior).
  File? _copia(String clave) {
    final f = _listos[clave] ?? _copias[clave];
    return f != null && f.existsSync() ? f : null;
  }

  /// Hay en el teléfono alguna copia de todas estas rutas (la versión de
  /// ahora, la anterior o la del APK): se pueden mostrar ya, sin internet.
  bool hayCopia(Iterable<String> claves) =>
      _carpeta != null ||
      claves.every(
        (c) =>
            !_manifiesto.containsKey(c) ||
            _copia(c) != null ||
            _fabrica.containsKey(c),
      );

  /// Lee qué copia hay de cada archivo (guardado de la vez anterior).
  void _leerCopias(SharedPreferences prefs) {
    final dir = _dir;
    final guardado = prefs.getString(_clave);
    if (dir == null || guardado == null) return;
    final mapa = jsonDecode(guardado);
    if (mapa is! Map) return;
    for (final e in mapa.entries) {
      final f = File('${dir.path}/${e.value}');
      if (f.existsSync()) _copias['${e.key}'] = f;
    }
  }

  /// [f] es ahora la copia de [clave]; se guarda en un rato (juntando las
  /// de muchos archivos en una sola escritura).
  void _anotarCopia(String clave, File f) {
    _copias[clave] = f;
    _guardarCopias ??= Timer(const Duration(seconds: 2), () {
      _guardarCopias = null;
      unawaited(_escribirCopias());
    });
  }

  Future<void> _escribirCopias() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _clave,
        jsonEncode({
          for (final e in _copias.entries) e.key: e.value.uri.pathSegments.last,
        }),
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'recursos.copias');
    }
  }

  /// Lo que el servidor ya no tiene no guarda copia (se borra al limpiar).
  void _soltarCopiasSobrantes() {
    final antes = _copias.length;
    _copias.removeWhere((clave, _) => !_manifiesto.containsKey(clave));
    if (_copias.length != antes) unawaited(_escribirCopias());
  }
}
