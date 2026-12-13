import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../errores/errores.dart';

/// Lo que se ganó y todavía no se vio: el ÚNICO que sabe qué es nuevo.
/// Cualquier pantalla pregunta [esNuevo] y muestra la marca «¡Nuevo!»; al
/// ver el elemento se llama [visto]. Queda guardado en el teléfono, así se
/// ve al instante y sin conexión.
class Novedades extends ChangeNotifier {
  Novedades._();

  static final Novedades instancia = Novedades._();

  static const _clave = 'novedades_v1';

  final Set<String> _nuevos = {};
  bool _cargado = false;

  static String _llave(String tipo, String id) => '$tipo:$id';

  /// Trae lo guardado (una sola vez).
  Future<void> cargar() async {
    if (_cargado) return;
    _cargado = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _nuevos.addAll(prefs.getStringList(_clave) ?? const []);
      notifyListeners();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'novedades.cargar');
    }
  }

  bool esNuevo(String tipo, String id) => _nuevos.contains(_llave(tipo, id));

  /// Cuántas cosas nuevas hay de ese tipo (para los numeritos).
  int cantidad(String tipo) =>
      _nuevos.where((k) => k.startsWith('$tipo:')).length;

  /// Algo recién ganado.
  void agregar(String tipo, Iterable<String> ids) {
    final antes = _nuevos.length;
    for (final id in ids) {
      _nuevos.add(_llave(tipo, id));
    }
    if (_nuevos.length == antes) return;
    unawaited(_guardar());
    notifyListeners();
  }

  /// Ya se vio.
  void visto(String tipo, String id) {
    if (!_nuevos.remove(_llave(tipo, id))) return;
    unawaited(_guardar());
    notifyListeners();
  }

  Future<void> _guardar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_clave, _nuevos.toList());
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'novedades.guardar');
    }
  }
}
