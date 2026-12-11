import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../errores/errores.dart';
import '../resources/recursos.dart';
import 'app_colors.dart';
import 'app_style.dart';
import '../interfaz/interfaz.dart';

/// Un tema del juego: el estilo (colorido de niños o liso) y sus colores.
@immutable
class Tema {
  const Tema({
    required this.id,
    required this.nombre,
    required this.estilo,
    this.fondo = const Color(0xFFFFFFFF),
    this.superficie = const Color(0xFFFFFFFF),
    this.detalle = const Color(0xFFC49A2C),
    this.borde = const Color(0xFFDDB955),
    this.apagado = const Color(0xFFE9E5DC),
    this.texto = const Color(0xFF2B2B2B),
    this.textoSuave = const Color(0xFF6B6B6B),
  });

  final String id;
  final String nombre;
  final AppStyle estilo;

  /// Fondo de las pantallas (en el estilo colorido va la escena de cielo).
  final Color fondo;

  /// Tarjetas y campos.
  final Color superficie;

  /// Textos, íconos y bordes destacados.
  final Color detalle;

  /// Bordes finos.
  final Color borde;
  final Color apagado;
  final Color texto;
  final Color textoSuave;

  bool get colorido => estilo == AppStyle.playful;

  /// Desde el JSON del servidor (null si le falta algo esencial).
  static Tema? desdeJson(Map<String, dynamic> j) {
    final id = j['id'];
    final nombre = j['nombre'];
    if (id is! String || nombre is! String) return null;
    Color c(String k, Color si) => _color(j[k]) ?? si;
    return Tema(
      id: id,
      nombre: nombre,
      estilo: j['estilo'] == 'ninos' ? AppStyle.playful : AppStyle.minimal,
      fondo: c('fondo', const Color(0xFFFFFFFF)),
      superficie: c('superficie', const Color(0xFFFFFFFF)),
      detalle: c('detalle', const Color(0xFFC49A2C)),
      borde: c('borde', const Color(0xFFDDB955)),
      apagado: c('apagado', const Color(0xFFE9E5DC)),
      texto: c('texto', const Color(0xFF2B2B2B)),
      textoSuave: c('texto_suave', const Color(0xFF6B6B6B)),
    );
  }

  static Color? color(Object? v) => _color(v);

  static Color? _color(Object? v) {
    if (v is! String) return null;
    final hex = v.startsWith('#') ? v.substring(1) : v;
    // #RRGGBB, o #AARRGGBB con transparencia.
    if (hex.length != 6 && hex.length != 8) return null;
    final n = int.tryParse(hex, radix: 16);
    if (n == null) return null;
    return Color(hex.length == 6 ? 0xFF000000 | n : n);
  }
}

/// Los temas que se pueden elegir (Ajustes → Temas). La lista vive en el
/// servidor (contenido/recursos/assets/temas/temas.json): se agregan o
/// cambian sin compilar. El de niños viene puesto para todos.
class Temas extends ChangeNotifier {
  Temas._();

  static final instancia = Temas._();

  static const _clave = 'tema';

  /// El que viene puesto al instalar.
  static const predefinido = 'ninos';

  /// Lo que trae la app (igual al archivo del servidor).
  static List<Tema> get deLaApp => <Tema>[
    Tema(
      id: 'ninos',
      nombre: Interfaz.t('theme.temas.ninos', 'Niños'),
      estilo: AppStyle.playful,
    ),
    Tema(
      id: 'blanco',
      nombre: Interfaz.t('theme.temas.blanco', 'Blanco'),
      estilo: AppStyle.minimal,
    ),
    Tema(
      id: 'arena',
      nombre: Interfaz.t('theme.temas.arena', 'Arena'),
      estilo: AppStyle.minimal,
      fondo: Color(0xFFF5EBDD),
      superficie: Color(0xFFFFF9F0),
      detalle: Color(0xFF8B5A2B),
      borde: Color(0xFFA47148),
      apagado: Color(0xFFE8DCC8),
      texto: Color(0xFF3B2A1E),
      textoSuave: Color(0xFF7A6352),
    ),
    Tema(
      id: 'cielo',
      nombre: Interfaz.t('theme.temas.cielo', 'Cielo'),
      estilo: AppStyle.minimal,
      fondo: Color(0xFFE3F2FB),
      superficie: Color(0xFFFFFFFF),
      detalle: Color(0xFF1F3A68),
      borde: Color(0xFF2C4F86),
      apagado: Color(0xFFD3E3F0),
      texto: Color(0xFF14243F),
      textoSuave: Color(0xFF4A5D7A),
    ),
    Tema(
      id: 'pastel',
      nombre: Interfaz.t('theme.temas.pastel', 'Pastel'),
      estilo: AppStyle.minimal,
      fondo: Color(0xFFFDEFF4),
      superficie: Color(0xFFFFFFFF),
      detalle: Color(0xFF5B3A70),
      borde: Color(0xFF3D3D4E),
      apagado: Color(0xFFEEE3EA),
      texto: Color(0xFF2E2A35),
      textoSuave: Color(0xFF6A6175),
    ),
    Tema(
      id: 'menta',
      nombre: Interfaz.t('theme.temas.menta', 'Menta'),
      estilo: AppStyle.minimal,
      fondo: Color(0xFFE6F5EE),
      superficie: Color(0xFFFFFFFF),
      detalle: Color(0xFF23634A),
      borde: Color(0xFF2F7A5C),
      apagado: Color(0xFFD5EADF),
      texto: Color(0xFF1C3329),
      textoSuave: Color(0xFF4F6B5F),
    ),
  ];

  /// La del servidor; mientras no llegó, la de la app (se arma al pedirla,
  /// así toma los textos de la interfaz ya cargados).
  List<Tema>? _lista;
  String _id = predefinido;
  SharedPreferences? _prefs;

  List<Tema> get lista => _lista ?? deLaApp;

  /// Letra sobre el fondo de noche (cielo oscuro). Vienen puestas en la app
  /// y se cambian desde temas.json, bloque "noche".
  Color nocheTexto = const Color(0xFFFFFFFF);
  Color nocheTextoSuave = const Color(0xFFDCE6F5);

  /// Borde de la letra que va sobre el cielo (temas.json, "noche" y "dia":
  /// "halo" y "halo_grosor"). De noche viene claro, así cualquier letra se
  /// lee aunque sea oscura; de día viene apagado (null).
  Color? nocheHalo = const Color(0xF2FFFFFF);
  double nocheHaloGrosor = 1.1;
  Color? diaHalo;
  double diaHaloGrosor = 1.1;

  /// El tema puesto (si el guardado ya no existe, el de niños).
  Tema get actual =>
      lista.where((t) => t.id == _id).firstOrNull ??
      lista.where((t) => t.id == predefinido).firstOrNull ??
      deLaApp.first;

  /// Al abrir la app: el tema guardado en el teléfono y la lista del
  /// servidor (si todavía no llegó, la de la app).
  Future<void> iniciar() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      _id = _prefs?.getString(_clave) ?? predefinido;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'temas.iniciar');
    }
    _aplicar();
  }

  /// Lee la lista del servidor.
  Future<void> cargar() async {
    try {
      final j = jsonDecode(
        await Recursos.instance.texto('assets/temas/temas.json'),
      );
      final noche = j is Map ? j['noche'] : null;
      if (noche is Map) {
        nocheTexto = Tema.color(noche['texto']) ?? nocheTexto;
        nocheTextoSuave = Tema.color(noche['texto_suave']) ?? nocheTextoSuave;
        if (noche.containsKey('halo')) nocheHalo = Tema.color(noche['halo']);
        nocheHaloGrosor = _grosor(noche['halo_grosor'], nocheHaloGrosor);
      }
      final dia = j is Map ? j['dia'] : null;
      if (dia is Map) {
        if (dia.containsKey('halo')) diaHalo = Tema.color(dia['halo']);
        diaHaloGrosor = _grosor(dia['halo_grosor'], diaHaloGrosor);
      }
      final temas = j is Map ? j['temas'] : null;
      if (temas is! List) return;
      final lista = [
        for (final t in temas)
          if (t is Map) ?Tema.desdeJson(Map<String, dynamic>.from(t)),
      ];
      if (lista.isEmpty) return;
      _lista = lista;
      _aplicar();
      notifyListeners();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'temas.cargar');
    }
  }

  static double _grosor(Object? v, double antes) =>
      v is num ? v.toDouble().clamp(0.5, 4) : antes;

  /// Elige un tema y lo guarda en el teléfono.
  Future<void> elegir(String id) async {
    _id = id;
    _aplicar();
    notifyListeners();
    _redibujarTodo();
    try {
      await _prefs?.setString(_clave, id);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'temas.elegir');
    }
  }

  /// Los colores se leen al dibujar: al cambiar de tema se redibuja todo lo
  /// que está abierto (también las pantallas de atrás), sin cerrar nada.
  static void _redibujarTodo() {
    void marcar(Element e) {
      e.markNeedsBuild();
      e.visitChildren(marcar);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(marcar);
  }

  /// Pone los colores del tema en la paleta que usa toda la app.
  void _aplicar() {
    final t = actual;
    AppColors.background = t.fondo;
    AppColors.surface = t.superficie;
    AppColors.gold = t.detalle;
    AppColors.goldSoft = t.borde;
    AppColors.apagado = t.apagado;
    AppColors.textPrimary = t.texto;
    AppColors.textSecondary = t.textoSuave;
  }
}
