import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../errores/errores.dart';
import '../resources/recursos.dart';
import '../interfaz/interfaz.dart';

/// Un paso de guía o una ayuda: título, texto (uno para niños y otro para
/// mayores), dibujos y gesto de la ovejita. Sale del contenido
/// (assets/guias/guias.json): se cambia sin compilar.
class PasoGuia {
  const PasoGuia({
    required this.titulo,
    required this.texto,
    required this.textoNinos,
    required this.imagenes,
    required this.gesto,
    required this.version,
    this.boton,
    this.accion,
  });

  final String titulo;
  final String texto;
  final String? textoNinos;

  /// Rutas del contenido, o «icono:espiga», «icono:talento»,
  /// «icono:lampara» para los dibujos que hace el juego.
  final List<String> imagenes;

  /// Gesto de la ovejita (happy, greeting, celebrating, thinking…).
  final String gesto;

  /// Subirla hace que la ayuda vuelva a salir una vez.
  final int version;

  /// Texto del botón de esta página (si no, Siguiente / ¡Listo!).
  final String? boton;

  /// A dónde lleva el botón: biblia, mapa, trivia, minijuegos, misiones,
  /// desafios, rebano, jugadores, comer (las ventanas del servidor).
  final String? accion;

  String textoPara({required bool ninos}) =>
      ninos ? (textoNinos ?? texto) : texto;

  factory PasoGuia.desdeJson(Map<String, dynamic> j) => PasoGuia(
    titulo: (j['titulo'] as String?) ?? '',
    texto: (j['texto'] as String?) ?? '',
    textoNinos: j['texto_ninos'] as String?,
    imagenes: [for (final i in (j['imagenes'] as List?) ?? const []) '$i'],
    gesto: (j['gesto'] as String?) ?? 'happy',
    version: (j['version'] as num?)?.toInt() ?? 1,
    boton: j['boton'] as String?,
    accion: j['accion'] as String?,
  );
}

/// Ayuda de primera vez de un lugar: una página o varias (se navega con
/// Siguiente).
class Ayuda {
  const Ayuda({required this.pasos, required this.version});

  final List<PasoGuia> pasos;
  final int version;

  /// Una sola página ({titulo, texto…}) o varias ({version, pasos: [...]}).
  factory Ayuda.desdeJson(Map<String, dynamic> j) {
    final pasos = j['pasos'];
    if (pasos is List) {
      return Ayuda(
        pasos: [
          for (final p in pasos)
            PasoGuia.desdeJson(Map<String, dynamic>.from(p as Map)),
        ],
        version: (j['version'] as num?)?.toInt() ?? 1,
      );
    }
    final uno = PasoGuia.desdeJson(j);
    return Ayuda(pasos: [uno], version: uno.version);
  }
}

/// Cómo se ve el botón de ayuda «?» (contenido: guias.json → «boton»).
class EstiloBotonAyuda {
  EstiloBotonAyuda({
    this.cadaSegundos = 6,
    this.flecha = true,
    String? textoFlecha,
    this.color = 'azul',
  }) : textoFlecha = textoFlecha ?? Interfaz.t('guias.guias.ayuda', '¿Ayuda?');

  /// Cada cuántos segundos se mueve para llamar la atención.
  final int cadaSegundos;

  /// Si aparece la flechita que lo señala.
  final bool flecha;
  final String textoFlecha;

  /// Color del juego por nombre (azul, verde, naranja…) o '#RRGGBB'.
  final String color;

  factory EstiloBotonAyuda.desdeJson(Map<String, dynamic> j) =>
      EstiloBotonAyuda(
        cadaSegundos: ((j['cada_segundos'] as num?)?.toInt() ?? 6).clamp(2, 60),
        flecha: j['flecha'] is bool ? j['flecha'] as bool : true,
        textoFlecha:
            (j['texto_flecha'] as String?) ??
            Interfaz.t('guias.guias.ayuda_2', '¿Ayuda?'),
        color: (j['color'] as String?) ?? 'azul',
      );
}

/// Las guías del juego: la guía completa (Ajustes), guías por nombre (las
/// puede abrir un aviso del servidor) y las ayudas de primera vez.
class Guias {
  Guias._();

  static List<PasoGuia> _completa = const [];
  static Map<String, List<PasoGuia>> _guias = const {};
  static Map<String, Ayuda> _ayudas = const {};
  static EstiloBotonAyuda _boton = EstiloBotonAyuda();
  static Future<void>? _carga;

  /// Cómo se ve el botón «?».
  static EstiloBotonAyuda get boton => _boton;

  static Future<void> cargar() => _carga ??= _leer();

  static Future<void> _leer() async {
    try {
      final j = jsonDecode(
        await Recursos.instance.texto('assets/guias/guias.json'),
      ) as Map;
      _completa = [
        for (final p in (j['guia_completa'] as List?) ?? const [])
          PasoGuia.desdeJson(Map<String, dynamic>.from(p as Map)),
      ];
      _guias = {
        for (final e in ((j['guias'] as Map?) ?? const {}).entries)
          if (!'${e.key}'.startsWith('_') && e.value is List)
            '${e.key}': [
              for (final p in e.value as List)
                PasoGuia.desdeJson(Map<String, dynamic>.from(p as Map)),
            ],
      };
      _boton = j['boton'] is Map
          ? EstiloBotonAyuda.desdeJson(
              Map<String, dynamic>.from(j['boton'] as Map),
            )
          : EstiloBotonAyuda();
      _ayudas = {
        for (final e in ((j['ayudas'] as Map?) ?? const {}).entries)
          if (!'${e.key}'.startsWith('_'))
            '${e.key}': Ayuda.desdeJson(
              Map<String, dynamic>.from(e.value as Map),
            ),
      };
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'guias.cargar');
      // Se reintenta la próxima vez (sin conexión la primera vez).
      _carga = null;
    }
  }

  static List<PasoGuia> get completa => _completa;

  static Ayuda? ayuda(String clave) => _ayudas[clave];

  /// Una guía por su nombre (sección «guias»); «completa» es la de Ajustes.
  static List<PasoGuia>? guia(String nombre) =>
      nombre == 'completa' ? _completa : _guias[nombre];

  static String _claveVista(String usuario, String clave, int version) =>
      'ayuda_vista_v1:$usuario:$clave:$version';

  static Future<bool> yaVista(String usuario, String clave, int version) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_claveVista(usuario, clave, version)) ?? false;
  }

  static Future<void> marcarVista(
    String usuario,
    String clave,
    int version,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_claveVista(usuario, clave, version), true);
  }

  /// Para que las ayudas vuelvan a salir (Ajustes) o al cerrar sesión.
  static Future<void> reiniciar(String usuario) async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in prefs.getKeys().toList()) {
      if (k.startsWith('ayuda_vista_v1:$usuario:')) await prefs.remove(k);
    }
  }
}
