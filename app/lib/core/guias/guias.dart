import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../errores/errores.dart';
import '../resources/recursos.dart';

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

  String textoPara({required bool ninos}) =>
      ninos ? (textoNinos ?? texto) : texto;

  factory PasoGuia.desdeJson(Map<String, dynamic> j) => PasoGuia(
    titulo: (j['titulo'] as String?) ?? '',
    texto: (j['texto'] as String?) ?? '',
    textoNinos: j['texto_ninos'] as String?,
    imagenes: [for (final i in (j['imagenes'] as List?) ?? const []) '$i'],
    gesto: (j['gesto'] as String?) ?? 'happy',
    version: (j['version'] as num?)?.toInt() ?? 1,
  );
}

/// Las guías del juego: la guía completa (Ajustes) y las ayudas de primera
/// vez de cada lugar.
class Guias {
  Guias._();

  static List<PasoGuia> _completa = const [];
  static Map<String, PasoGuia> _ayudas = const {};
  static Future<void>? _carga;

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
      _ayudas = {
        for (final e in ((j['ayudas'] as Map?) ?? const {}).entries)
          if (!'${e.key}'.startsWith('_'))
            '${e.key}': PasoGuia.desdeJson(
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

  static PasoGuia? ayuda(String clave) => _ayudas[clave];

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
