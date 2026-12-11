// Recursos: lo que trae el APK (assets/fabrica/, lo arma scripts/fabrica.py
// al compilar con los mismos archivos y hashes publicados).
part of '../recursos.dart';

extension RecursosFabrica on Recursos {
  /// Lo básico que trae el APK (assets/fabrica/, lo arma scripts/fabrica.py
  /// al compilar con los mismos archivos y hashes publicados).
  Future<Map<String, Recurso>> _leerFabrica() async {
    if (_traerPrueba != null) return const {};
    try {
      final lista = Recursos._leer(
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
    if (_dir == null || fabrica.isEmpty) return;
    for (final r in _manifiesto.values.toList()) {
      if (_listos.containsKey(r.clave) || fabrica[r.clave]?.hash != r.hash) {
        continue;
      }
      // Por obtener: si una pantalla ya lo pidió, es la misma copia.
      await obtener(r.clave);
    }
  }

  /// Copia del APK al teléfono un archivo que viene igual en el APK.
  Future<File?> _sacarDelApk(Recurso r, Directory dir) async {
    try {
      final data = await rootBundle.load('assets/fabrica/${r.nombreLocal}');
      final f = File('${dir.path}/${r.nombreLocal}');
      await f.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      return _quedoListo(r.clave, f);
    } catch (fallo, pila) {
      // Si no está en el APK, se baja del servidor como siempre.
      Errores.anotar(fallo, pila, 'recursos.desempaquetar');
      return _descargar(r, dir);
    }
  }

  /// La versión que trae el APK de un archivo, aunque el servidor ya tenga
  /// otra más nueva (mejor la vieja que nada mientras baja la nueva).
  Future<Uint8List?> _delApk(String clave) async {
    final r = _fabrica[clave];
    if (r == null) return null;
    try {
      final data = await rootBundle.load('assets/fabrica/${r.nombreLocal}');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'recursos.del_apk');
      return null;
    }
  }
}
