import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../errores/errores.dart';
import '../resources/recursos.dart';
import 'grilla_botones.dart';

/// Textos, botones y pantallas que se cambian desde el servidor, sin
/// compilar (contenido/recursos/assets/interfaz/interfaz.json):
///
/// - `textos`: «clave»: «texto» (con {{valores}} del servidor).
/// - `botones`: «id»: {oculto, apagado, mensaje, texto, accion}.
/// - `pantallas`: «NombreDeLaPantalla»: {apagada, mensaje, escala_texto}.
///
/// El APK trae su copia (precarga) y cada texto su valor de fábrica: sin
/// internet todo funciona. Los cambios llegan por hash al abrir el juego.
/// Se lee una vez y queda en memoria (no consulta nada al tocar).
class Interfaz extends ChangeNotifier {
  Interfaz._();

  static final Interfaz instance = Interfaz._();
  static const archivo = 'assets/interfaz/interfaz.json';

  Map<String, String> _textos = const {};
  Map<String, BotonServidorDatos> _botones = const {};
  Map<String, PantallaServidorDatos> _pantallas = const {};
  String? _huella;

  /// Lee el archivo (si cambió desde la última vez) y avisa para redibujar.
  Future<void> cargar() async {
    final huella = Recursos.instance.huella(archivo);
    if (_huella != null && huella == _huella) return;
    try {
      final raw = jsonDecode(await Recursos.instance.texto(archivo));
      if (raw is! Map) return;
      Map<String, dynamic> mapa(Object? m) =>
          m is Map ? Map<String, dynamic>.from(m) : const {};
      _textos = {
        for (final e in mapa(raw['textos']).entries)
          if (e.value is String) e.key: e.value as String,
      };
      _botones = {
        for (final e in mapa(raw['botones']).entries)
          if (e.value is Map) e.key: BotonServidorDatos.fromJson(mapa(e.value)),
      };
      _pantallas = {
        for (final e in mapa(raw['pantallas']).entries)
          if (e.value is Map)
            e.key: PantallaServidorDatos.fromJson(mapa(e.value)),
      };
      _huella = huella;
      notifyListeners();
    } on Object catch (fallo, pila) {
      // Archivo roto o sin bajar: quedan los textos de fábrica.
      Errores.anotar(fallo, pila, 'interfaz.cargar');
    }
  }

  /// Texto de [clave] o, si el servidor no tiene uno, el de [fabrica].
  static String t(String clave, String fabrica) {
    final s = instance._textos[clave];
    return (s == null || s.trim().isEmpty) ? fabrica : s;
  }

  static BotonServidorDatos? boton(String? id) =>
      id == null ? null : instance._botones[id];

  static PantallaServidorDatos? pantalla(String id) => instance._pantallas[id];
}

class BotonServidorDatos {
  const BotonServidorDatos({
    this.oculto = false,
    this.apagado = false,
    this.mensaje,
    this.texto,
    this.accion,
  });

  /// No se muestra.
  final bool oculto;

  /// Se ve, pero al tocarlo muestra [mensaje] en vez de hacer lo suyo.
  final bool apagado;
  final String? mensaje;

  /// Otro texto en el botón.
  final String? texto;

  /// Otro destino al tocar (como los avisos: «biblia», «juego:honda»,
  /// «enlace:https://…»).
  final String? accion;

  factory BotonServidorDatos.fromJson(Map<String, dynamic> j) {
    String? s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    return BotonServidorDatos(
      oculto: j['oculto'] == true,
      apagado: j['apagado'] == true,
      mensaje: s(j['mensaje']),
      texto: s(j['texto']),
      accion: s(j['accion']),
    );
  }
}

class PantallaServidorDatos {
  const PantallaServidorDatos({
    this.apagada = false,
    this.mensaje,
    this.escalaTexto = 1,
    this.orden = const [],
    this.ocultas = const {},
    this.columnas,
  });

  /// Botones de la pantalla de a 1, 2 o 3 por fila (null: lo de fábrica).
  final int? columnas;

  /// Orden de las secciones (ids); las que no figuran van después, como
  /// vienen.
  final List<String> orden;

  /// Secciones que no se muestran.
  final Set<String> ocultas;

  /// Muestra un aviso («vuelve pronto») en vez de la pantalla.
  final bool apagada;
  final String? mensaje;

  /// Tamaño de letra de toda la pantalla (1 = normal).
  final double escalaTexto;

  factory PantallaServidorDatos.fromJson(
    Map<String, dynamic> j,
  ) => PantallaServidorDatos(
    apagada: j['apagada'] == true,
    mensaje: j['mensaje'] is String ? j['mensaje'] as String : null,
    escalaTexto: ((j['escala_texto'] as num?)?.toDouble() ?? 1).clamp(0.7, 1.5),
    orden: [
      for (final x in (j['orden'] is List ? j['orden'] as List : const []))
        '$x',
    ],
    ocultas: {
      for (final x in (j['ocultas'] is List ? j['ocultas'] as List : const []))
        '$x',
    },
  );
}

/// Secciones de una pantalla en el orden que diga el servidor
/// (`pantallas.NombreDePantalla.orden` / `ocultas`). Sin datos, quedan
/// como vienen. Las secciones de [botones] que quedan seguidas se muestran
/// en grilla de `columnas` (del servidor; si no dice, [columnasFabrica]).
List<Widget> seccionesServidor(
  String pantalla,
  List<(String, List<Widget>)> secciones, {
  Set<String> botones = const {},
  int columnasFabrica = 2,
}) {
  final p = Interfaz.pantalla(pantalla);
  final visibles = [
    for (final s in secciones)
      if (p == null || !p.ocultas.contains(s.$1)) s,
  ];
  if (p != null && p.orden.isNotEmpty) {
    int pos(String id) {
      final i = p.orden.indexOf(id);
      return i < 0 ? p.orden.length : i;
    }

    final indice = {for (final (i, s) in visibles.indexed) s.$1: i};
    visibles.sort((a, b) {
      final c = pos(a.$1).compareTo(pos(b.$1));
      return c != 0 ? c : indice[a.$1]!.compareTo(indice[b.$1]!);
    });
  }
  final columnas = p?.columnas ?? columnasFabrica;
  final salida = <Widget>[];
  var grupo = <Widget>[];
  void cerrar() {
    if (grupo.isEmpty) return;
    salida
      ..add(GrillaBotones(columnas: columnas, botones: grupo))
      ..add(const SizedBox(height: 12));
    grupo = [];
  }

  for (final s in visibles) {
    if (botones.contains(s.$1)) {
      // Solo el botón (los espacios los pone la grilla).
      grupo.addAll(s.$2.where((w) => w is! SizedBox));
    } else {
      cerrar();
      salida.addAll(s.$2);
    }
  }
  cerrar();
  return salida;
}
