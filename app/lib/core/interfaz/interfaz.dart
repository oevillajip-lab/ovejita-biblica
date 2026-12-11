import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../errores/errores.dart';
import '../resources/recursos.dart';
import 'boton_servidor.dart';
import 'grilla_botones.dart';

/// Textos, botones y pantallas que se cambian desde el servidor, sin
/// compilar (contenido/recursos/assets/interfaz/interfaz.json):
///
/// - `textos`: «clave»: «texto» (con {{valores}} del servidor).
/// - `botones`: «id»: {oculto, apagado, mensaje, texto, accion} y lo visual
///   de cualquier pieza con id: {escala, mover, girar, opacidad, imagen,
///   latido, girando} (ver [BotonServidorDatos]).
/// - `imagenes`: «assets/…png»: lo mismo, para cada vez que el juego usa
///   ese dibujo (cambiarlo por otro, agrandarlo, hacerlo tocable…).
/// - `pantallas`: «NombreDeLaPantalla»: {apagada, mensaje, escala_texto};
///   sus secciones son piezas con id «Pantalla.seccion».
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
  Map<String, BotonServidorDatos> _imagenes = const {};
  String? _huella;

  /// Lee el archivo (si cambió desde la última vez) y avisa para redibujar.
  Future<void> cargar() async {
    final huella = Recursos.instance.huella(archivo);
    if (_huella != null && huella == _huella) return;
    try {
      final raw = jsonDecode(await Recursos.instance.texto(archivo));
      if (raw is! Map) return;
      usar(raw);
      _huella = huella;
    } on Object catch (fallo, pila) {
      // Archivo roto o sin bajar: quedan los textos de fábrica.
      Errores.anotar(fallo, pila, 'interfaz.cargar');
    }
  }

  /// Toma los datos ya leídos de interfaz.json (también para las pruebas).
  void usar(Map<dynamic, dynamic> raw) {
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
    _imagenes = {
      for (final e in mapa(raw['imagenes']).entries)
        if (e.value is Map) e.key: BotonServidorDatos.fromJson(mapa(e.value)),
    };
    _pantallas = {
      for (final e in mapa(raw['pantallas']).entries)
        if (e.value is Map)
          e.key: PantallaServidorDatos.fromJson(mapa(e.value)),
    };
    notifyListeners();
  }

  /// Texto de [clave] o, si el servidor no tiene uno, el de [fabrica].
  static String t(String clave, String fabrica) {
    final s = instance._textos[clave];
    return (s == null || s.trim().isEmpty) ? fabrica : s;
  }

  /// Como [t], con huecos {1}, {2}… que se llenan con [valores] (el
  /// servidor puede mover los huecos de lugar o sacarlos).
  static String f(String clave, String fabrica, List<Object?> valores) {
    var s = t(clave, fabrica);
    for (var i = 0; i < valores.length; i++) {
      s = s.replaceAll('{${i + 1}}', '${valores[i]}');
    }
    return s;
  }

  static BotonServidorDatos? boton(String? id) =>
      id == null ? null : instance._botones[id];

  static PantallaServidorDatos? pantalla(String id) => instance._pantallas[id];

  /// Lo que el servidor cambia de un dibujo, en todos lados donde se usa.
  static BotonServidorDatos? imagen(String asset) => instance._imagenes[asset];
}

class BotonServidorDatos {
  const BotonServidorDatos({
    this.oculto = false,
    this.apagado = false,
    this.mensaje,
    this.titulo,
    this.aviso = false,
    this.texto,
    this.accion,
    this.escala = 1,
    this.moverX = 0,
    this.moverY = 0,
    this.girar = 0,
    this.opacidad = 1,
    this.imagen,
    this.latido = 0,
    this.latidoSegundos = 2.4,
    this.girando = 0,
  });

  /// No se muestra.
  final bool oculto;

  /// Se ve, pero al tocarlo muestra [mensaje] en vez de hacer lo suyo.
  final bool apagado;

  /// Mensaje al tocar: con [apagado] reemplaza lo que hace; sin él, en una
  /// pieza que no hacía nada, la vuelve tocable y muestra este aviso.
  final String? mensaje;

  /// Título del aviso de [mensaje].
  final String? titulo;

  /// [mensaje] sale como cartelito abajo (que se va solo) en vez de
  /// ventana.
  final bool aviso;

  /// Otro texto en el botón.
  final String? texto;

  /// Otro destino al tocar (como los avisos: «biblia», «juego:honda»,
  /// «enlace:https://…»). En una pieza que no hacía nada, la vuelve tocable.
  final String? accion;

  /// Tamaño (1 = como viene; 1.1 = 10 % más grande).
  final double escala;

  /// Correrla en puntos (derecha y abajo positivos).
  final double moverX;
  final double moverY;

  /// Inclinarla, en grados.
  final double girar;

  /// Transparencia (1 = se ve entera).
  final double opacidad;

  /// Otro dibujo del contenido en su lugar, del mismo tamaño.
  final String? imagen;

  /// Late siempre: cuánto crece (0.05 = 5 %; 0 = quieta).
  final double latido;

  /// Cuánto dura cada latido, en segundos.
  final double latidoSegundos;

  /// Gira sin parar: segundos por vuelta (0 = no gira; negativo, al revés).
  final double girando;

  /// Cambia algo de cómo se ve.
  bool get cambiaVista =>
      escala != 1 ||
      moverX != 0 ||
      moverY != 0 ||
      girar != 0 ||
      opacidad != 1 ||
      imagen != null ||
      latido != 0 ||
      girando != 0;

  /// Al tocar hace algo que manda el servidor.
  bool get tocaServidor => apagado || accion != null || mensaje != null;

  factory BotonServidorDatos.fromJson(Map<String, dynamic> j) {
    String? s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    double n(Object? v, double si, double min, double max) =>
        v is num ? v.toDouble().clamp(min, max) : si;
    final mover = j['mover'];
    double eje(int i) => mover is List && mover.length > i && mover[i] is num
        ? (mover[i] as num).toDouble().clamp(-400, 400)
        : 0;
    return BotonServidorDatos(
      oculto: j['oculto'] == true,
      apagado: j['apagado'] == true,
      mensaje: s(j['mensaje']),
      titulo: s(j['titulo']),
      aviso: j['aviso'] == true,
      texto: s(j['texto']),
      accion: s(j['accion']),
      escala: n(j['escala'], 1, 0.2, 4),
      moverX: eje(0),
      moverY: eje(1),
      girar: n(j['girar'], 0, -360, 360),
      opacidad: n(j['opacidad'], 1, 0, 1),
      imagen: s(j['imagen']),
      latido: n(j['latido'], 0, 0, 0.5),
      latidoSegundos: n(j['latido_segundos'], 2.4, 0.3, 20),
      girando: n(j['girando'], 0, -120, 120),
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
    this.halo,
  });

  /// Borde de la letra sobre el cielo en esta pantalla: true siempre, false
  /// nunca, null lo de temas.json.
  final bool? halo;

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
    halo: j['halo'] is bool ? j['halo'] as bool : null,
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

  // Cada sección es una pieza «Pantalla.seccion»: se puede agrandar, mover,
  // cambiar de dibujo, hacer latir o tocable desde el servidor.
  Widget pieza(String id, Widget w) =>
      w is SizedBox ? w : Pieza(id: '$pantalla.$id', child: w);
  for (final s in visibles) {
    if (botones.contains(s.$1)) {
      // Solo el botón (los espacios los pone la grilla).
      grupo.addAll([
        for (final w in s.$2)
          if (w is! SizedBox) pieza(s.$1, w),
      ]);
    } else {
      cerrar();
      salida.addAll([for (final w in s.$2) pieza(s.$1, w)]);
    }
  }
  cerrar();
  return salida;
}
