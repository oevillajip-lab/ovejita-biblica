import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/app_scope.dart';
import '../../../core/errores/errores.dart';
import 'marca.dart';

/// Las marcas de estudio de la Biblia de la partida que se está jugando.
///
/// Se ven al instante (copia en el teléfono) y se mandan al servidor, que
/// es donde quedan guardadas. Sin conexión, los cambios esperan en una
/// fila y se mandan solos cuando vuelve internet.
class EstudioBiblia extends ChangeNotifier {
  EstudioBiblia._();

  static final instancia = EstudioBiblia._();

  SupabaseClient? _cliente;
  String? _usuario;
  String? _partida;
  final Map<String, MarcaBiblia> _marcas = {};

  /// Cambios todavía sin mandar (por clave de marca).
  final Map<String, MarcaBiblia> _pendientes = {};
  bool _enviando = false;

  String get _claveCopia => 'estudio_biblia_v1:$_usuario:$_partida';
  String get _clavePendientes => 'estudio_biblia_pend_v1:$_usuario:$_partida';

  /// Cambios que todavía no llegaron al servidor.
  int get sinEnviar => _pendientes.length;

  /// Todas las marcas (sin las vacías).
  Iterable<MarcaBiblia> get marcas => _marcas.values;

  MarcaBiblia? marca(String libro, int capitulo, int versiculo) =>
      _marcas[MarcaBiblia.claveDe(libro, capitulo, versiculo)];

  /// Prepara las marcas de [usuario] en [partida]: primero la copia del
  /// teléfono, después lo del servidor.
  Future<void> abrir(
    SupabaseClient cliente,
    String usuario,
    String partida,
  ) async {
    final cambio = usuario != _usuario || partida != _partida;
    _cliente = cliente;
    _usuario = usuario;
    _partida = partida;
    if (cambio) {
      _marcas.clear();
      _pendientes.clear();
      await _leerCopia();
      notifyListeners();
    }
    await enviarPendientes();
    await _traer();
  }

  /// Guarda (o quita, si quedó vacía) una marca.
  Future<void> guardar(MarcaBiblia m) async {
    if (m.vacia) {
      _marcas.remove(m.clave);
    } else {
      _marcas[m.clave] = m;
    }
    _pendientes[m.clave] = m;
    notifyListeners();
    await _guardarCopia();
    await enviarPendientes();
  }

  /// Manda lo que quedó sin mandar.
  Future<void> enviarPendientes() async {
    final cliente = _cliente;
    if (cliente == null || _enviando || _pendientes.isEmpty) return;
    _enviando = true;
    try {
      for (final m in _pendientes.values.toList()) {
        await cliente.rpc<dynamic>(
          'biblia_marcar',
          params: {
            'p_libro': m.libro,
            'p_capitulo': m.capitulo,
            'p_versiculo': m.versiculo,
            'p_color': m.color,
            'p_favorito': m.favorito,
            'p_nota': m.nota,
          },
        );
        // Solo se saca si nadie la cambió mientras se mandaba.
        if (identical(_pendientes[m.clave], m)) _pendientes.remove(m.clave);
      }
    } catch (fallo, pila) {
      // Sin conexión: quedan en la fila y se reintenta después.
      Errores.anotar(fallo, pila, 'estudio_biblia.enviarPendientes');
    } finally {
      _enviando = false;
      await _guardarCopia();
    }
  }

  Future<void> _traer() async {
    final cliente = _cliente;
    if (cliente == null) return;
    try {
      final datos = await cliente.rpc<dynamic>('biblia_marcas');
      if (datos is! List) return;
      _marcas
        ..clear()
        ..addEntries([
          for (final j in datos)
            () {
              final m = MarcaBiblia.desdeJson(
                Map<String, dynamic>.from(j as Map),
              );
              return MapEntry(m.clave, m);
            }(),
        ]);
      // Lo que todavía no llegó al servidor manda sobre lo de allá.
      for (final p in _pendientes.values) {
        if (p.vacia) {
          _marcas.remove(p.clave);
        } else {
          _marcas[p.clave] = p;
        }
      }
      notifyListeners();
      await _guardarCopia();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'estudio_biblia.traer');
    }
  }

  Future<void> _leerCopia() async {
    final prefs = await SharedPreferences.getInstance();
    for (final (clave, destino) in [
      (_claveCopia, _marcas),
      (_clavePendientes, _pendientes),
    ]) {
      final raw = prefs.getString(clave);
      if (raw == null) continue;
      for (final j in jsonDecode(raw) as List) {
        final m = MarcaBiblia.desdeJson(Map<String, dynamic>.from(j as Map));
        destino[m.clave] = m;
      }
    }
  }

  Future<void> _guardarCopia() async {
    if (_usuario == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _claveCopia,
      jsonEncode([for (final m in _marcas.values) m.aJson()]),
    );
    await prefs.setString(
      _clavePendientes,
      jsonEncode([for (final m in _pendientes.values) m.aJson()]),
    );
  }

  /// Borra del teléfono las marcas de [usuario] (al cerrar sesión o borrar
  /// la cuenta; en el servidor quedan, salvo que se borre la cuenta).
  static Future<void> borrar(String usuario) async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in prefs.getKeys().toList()) {
      if (k.startsWith('estudio_biblia_') && k.contains(':$usuario:')) {
        await prefs.remove(k);
      }
    }
    final e = instancia;
    if (e._usuario == usuario) {
      e._marcas.clear();
      e._pendientes.clear();
      e._usuario = null;
      e._partida = null;
      e._cliente = null;
      e.notifyListeners();
    }
  }
}

/// Prepara las marcas del jugador (partida actual) y los colores.
Future<void> prepararEstudio(BuildContext context) async {
  final app = AppScope.of(context);
  final usuario = app.auth.currentUser?.id;
  unawaited(ColorMarcador.cargar());
  if (usuario == null) return;
  await EstudioBiblia.instancia.abrir(
    app.client,
    usuario,
    app.ageGroup.saveSlot,
  );
}
