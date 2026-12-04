import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../errores/errores.dart';
import '../../resources/recursos.dart';
import '../../theme/app_style.dart';

/// Cómo se ve un botón: lo que manda el servidor encima de lo de la app.
@immutable
class BotonDiseno {
  const BotonDiseno({
    this.titulo,
    this.color,
    this.imagen,
    this.accion,
    this.oculto = false,
  });

  /// A dónde lleva (un destino de «llevar a cualquier lugar»: «tienda»,
  /// «zona:egipto», «enlace:https://…»). Reemplaza lo que hace el botón; con
  /// un id nuevo crea un botón propio.
  final String? accion;

  /// No se muestra (sin sacarlo de la lista).
  final bool oculto;

  /// Texto debajo del botón (null: el de la app).
  final String? titulo;

  /// Color del botón en niños (null: el de la app).
  final Color? color;

  /// Dibujo del contenido en lugar del ícono (por ejemplo
  /// 'assets/iconos/armario.png').
  final String? imagen;

  factory BotonDiseno.desdeJson(Map<String, dynamic> j) => BotonDiseno(
    titulo: j['titulo'] is String ? j['titulo'] as String : null,
    color: DisenoDatos.colorDe(j['color']),
    imagen: j['imagen'] is String ? j['imagen'] as String : null,
    accion: j['accion'] is String && (j['accion'] as String).isNotEmpty
        ? j['accion'] as String
        : null,
    oculto: j['oculto'] == true,
  );
}

/// El orden de las pantallas, que vive en el servidor
/// (contenido/recursos/assets/diseno/diseno.json; ver docs/diseno.md).
///
/// La app conoce los destinos por su nombre (armario, biblia, rebano...);
/// el servidor decide dónde va cada uno, en qué orden y cómo se ve. Así
/// mover o cambiar botones no necesita compilar.
@immutable
class DisenoDatos {
  const DisenoDatos({
    required this.izquierda,
    required this.derecha,
    required this.barra,
    this.botones = const {},
    this.ovejitaPaseando = true,
    this.altoParaOvejita = 150,
    this.rellenoProtagonista = false,
    this.rellenoOvejas = ovejasPorDefecto,
    this.arriba = arribaPorDefecto,
    this.ocultar = const {},
  });

  /// Los botones chiquitos de arriba a la derecha, de izquierda a derecha:
  /// «ayuda», «avisos», «ajustes» o cualquier otro destino.
  final List<String> arriba;

  static const arribaPorDefecto = ['ayuda', 'avisos', 'ajustes'];

  /// Partes del inicio que no se muestran: «espigas», «talentos»,
  /// «lamparas», «panza», «estante».
  final Set<String> ocultar;

  /// Ovejas de los juegos que corren en los lugares vacíos.
  static const ovejasPorDefecto = [
    'assets/juegos/mundo/oveja-1.png',
    'assets/juegos/mundo/oveja-crema.png',
    'assets/juegos/mundo/oveja-gris.png',
    'assets/juegos/mundo/oveja-2.png',
  ];

  /// El relleno usa la ovejita del jugador (si no, ovejas de los juegos, así
  /// la protagonista no sale dos veces en la misma pantalla).
  final bool rellenoProtagonista;

  /// Dibujos de las ovejas del relleno.
  final List<String> rellenoOvejas;

  /// Botones a la izquierda de la ovejita en el inicio, de arriba abajo.
  final List<String> izquierda;

  /// Botones a la derecha de la ovejita.
  final List<String> derecha;

  /// La barra de abajo, de izquierda a derecha. El que se llama 'jugar'
  /// va más grande y levantado.
  final List<String> barra;

  /// Títulos, colores o dibujos que el servidor cambia por botón.
  final Map<String, BotonDiseno> botones;

  /// Si sobra mucho lugar en una pantalla, aparece la ovejita paseando.
  final bool ovejitaPaseando;

  /// Desde cuántos puntos de alto libre aparece la ovejita paseando.
  final double altoParaOvejita;

  /// Lo que trae la app si el servidor todavía no mandó nada.
  static const porDefecto = DisenoDatos(
    izquierda: ['armario', 'gestos', 'rebano'],
    derecha: ['album', 'historias', 'biblia'],
    barra: ['amigos', 'desafios', 'jugar', 'misiones', 'logros'],
  );

  /// El diseño actual: las pantallas se redibujan cuando cambia.
  static final instancia = ValueNotifier<DisenoDatos>(porDefecto);

  /// Lee el archivo (del teléfono, del servidor o el que trae el APK).
  static Future<void> cargar() async {
    try {
      final j = jsonDecode(
        await Recursos.instance.texto('assets/diseno/diseno.json'),
      );
      if (j is Map<String, dynamic>) instancia.value = desdeJson(j);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'diseno.cargar');
    }
  }

  /// Arma el diseño desde el JSON; lo que falta queda como [porDefecto].
  static DisenoDatos desdeJson(Map<String, dynamic> j) {
    final inicio = j['inicio'] is Map
        ? Map<String, dynamic>.from(j['inicio'] as Map)
        : const <String, dynamic>{};
    final relleno = j['relleno'] is Map
        ? Map<String, dynamic>.from(j['relleno'] as Map)
        : const <String, dynamic>{};
    final botones = j['botones'] is Map
        ? Map<String, dynamic>.from(j['botones'] as Map)
        : const <String, dynamic>{};
    return DisenoDatos(
      izquierda: _lista(inicio['izquierda']) ?? porDefecto.izquierda,
      derecha: _lista(inicio['derecha']) ?? porDefecto.derecha,
      barra: _lista(j['barra']) ?? porDefecto.barra,
      botones: {
        for (final e in botones.entries)
          if (e.value is Map)
            e.key: BotonDiseno.desdeJson(
              Map<String, dynamic>.from(e.value as Map),
            ),
      },
      ovejitaPaseando: relleno['ovejita_paseando'] is bool
          ? relleno['ovejita_paseando'] as bool
          : porDefecto.ovejitaPaseando,
      altoParaOvejita: relleno['alto_minimo'] is num
          ? (relleno['alto_minimo'] as num).toDouble()
          : porDefecto.altoParaOvejita,
      rellenoProtagonista: relleno['protagonista'] == true,
      rellenoOvejas: _lista(relleno['ovejas']) ?? ovejasPorDefecto,
      arriba: _lista(inicio['arriba']) ?? arribaPorDefecto,
      ocultar: {...?_lista(inicio['ocultar'])},
    );
  }

  static List<String>? _lista(Object? v) =>
      v is List ? [for (final x in v) '$x'] : null;

  /// Colores por nombre (los del juego) o en '#RRGGBB'.
  static Color? colorDe(Object? v) {
    if (v is! String) return null;
    final nombre = _colores[v.toLowerCase()];
    if (nombre != null) return nombre;
    final hex = v.startsWith('#') ? v.substring(1) : v;
    if (hex.length != 6) return null;
    final n = int.tryParse(hex, radix: 16);
    return n == null ? null : Color(0xFF000000 | n);
  }

  static const _colores = {
    'azul': PlayfulColors.blue,
    'amarillo': PlayfulColors.yellow,
    'naranja': PlayfulColors.orange,
    'verde': PlayfulColors.green,
    'morado': PlayfulColors.purple,
    'rojo': PlayfulColors.red,
  };
}
