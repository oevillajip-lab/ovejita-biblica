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

/// Cómo se ve la barra de abajo; lo manda el servidor en 'barra_estilo'.
@immutable
class BarraEstilo {
  const BarraEstilo({
    this.fondo,
    this.bloque,
    this.proporcion = 2.14,
    this.filas = 1,
    this.conNombre = false,
    this.alto = 26,
    this.altoJugar = 34,
    this.latido = true,
    this.latidoTodos = true,
    this.aro = true,
    this.imagenes = const {},
    this.bloqueAlto,
    this.bloqueFilas = 1,
    this.levantarJugar = 0.3,
    this.fuerzaJugar = 0.06,
    this.fuerzaTodos = 0.035,
  });

  /// Alto de la franja de bloques, desde abajo (null: toda la barra). Más
  /// baja que los dibujos, así los botones quedan mitad afuera.
  final double? bloqueAlto;

  /// Filas de bloques dentro de esa franja.
  final int bloqueFilas;

  /// Cuánto se levanta «¡A jugar!», en partes de su alto (0: al mismo nivel
  /// que los demás).
  final double levantarJugar;

  /// Cuánto crece «¡A jugar!» al latir (0,06 = 6 %).
  final double fuerzaJugar;

  /// Cuánto crecen los demás al latir.
  final double fuerzaTodos;

  /// Dibujo de cada botón de la barra (con su nombre adentro), por id.
  /// Solo lo usa la app nueva; la vieja sigue con sus íconos.
  final Map<String, String> imagenes;

  /// Dibujo de la base que va debajo de los botones (null: color liso).
  final String? fondo;

  /// Bloque del juego (por ejemplo los de la honda de David) que se repite
  /// uno al lado del otro para armar la base, sin estirarse. Si está, va en
  /// lugar de [fondo].
  final String? bloque;

  /// Ancho dividido alto del dibujo del bloque, para saber cuántos entran.
  final double proporcion;

  /// Cuántas filas de bloques arman la base.
  final int filas;

  /// Los dibujos de los botones ya traen el nombre escrito adentro: no se
  /// pone el texto debajo.
  final bool conNombre;

  /// Alto del dibujo de cada botón.
  final double alto;

  /// Alto del dibujo de «¡A jugar!» (el del medio).
  final double altoJugar;

  /// «¡A jugar!» late despacito.
  final bool latido;

  /// Los demás botones también laten, más suave y cada uno a su tiempo.
  final bool latidoTodos;

  /// Un aro de luz gira alrededor de «¡A jugar!».
  final bool aro;

  factory BarraEstilo.desdeJson(Map<String, dynamic> j) {
    double medida(Object? v, double si, double min, double max) =>
        v is num ? v.toDouble().clamp(min, max) : si;
    return BarraEstilo(
      fondo: j['fondo'] is String && (j['fondo'] as String).isNotEmpty
          ? j['fondo'] as String
          : null,
      bloque: j['bloque'] is String && (j['bloque'] as String).isNotEmpty
          ? j['bloque'] as String
          : null,
      proporcion: medida(j['proporcion'], 2.14, 0.3, 8),
      filas: j['filas'] is num ? (j['filas'] as num).toInt().clamp(1, 3) : 1,
      conNombre: j['con_nombre'] == true,
      alto: medida(j['alto'], 26, 18, 80),
      altoJugar: medida(j['alto_jugar'], 34, 24, 120),
      latido: j['latido'] != false,
      latidoTodos: j['latido_todos'] != false,
      aro: j['aro'] != false,
      bloqueAlto: j['bloque_alto'] is num
          ? (j['bloque_alto'] as num).toDouble().clamp(12, 200)
          : null,
      bloqueFilas: j['bloque_filas'] is num
          ? (j['bloque_filas'] as num).toInt().clamp(1, 3)
          : 1,
      levantarJugar: medida(j['levantar_jugar'], 0.3, 0, 0.8),
      fuerzaJugar: medida(j['fuerza_jugar'], 0.06, 0, 0.3),
      fuerzaTodos: medida(j['fuerza_todos'], 0.035, 0, 0.2),
      imagenes: j['imagenes'] is Map
          ? {
              for (final e in (j['imagenes'] as Map).entries)
                if (e.value is String && (e.value as String).isNotEmpty)
                  '${e.key}': e.value as String,
            }
          : const {},
    );
  }
}

/// Cómo se ven los botones de los costados de la ovejita en el inicio. Con
/// dibujos que ya traen el nombre adentro (medallones) no llevan cartel.
@immutable
class InicioEstilo {
  const InicioEstilo({this.tamano = 0, this.imagenes = const {}});

  /// Ancho y alto del dibujo de cada botón (0: círculo chico de siempre).
  final double tamano;

  /// Dibujo de cada botón, con su nombre adentro, por id.
  final Map<String, String> imagenes;

  /// Hay medallones: la app los dibuja grandes y sin cartel.
  bool get conMedallones => tamano > 0 && imagenes.isNotEmpty;

  factory InicioEstilo.desdeJson(Map<String, dynamic> j) {
    final imagenes = j['imagenes'];
    return InicioEstilo(
      tamano: j['tamano'] is num
          ? (j['tamano'] as num).toDouble().clamp(0, 120)
          : 0,
      imagenes: imagenes is Map
          ? {
              for (final e in imagenes.entries)
                if (e.value is String && (e.value as String).isNotEmpty)
                  '${e.key}': e.value as String,
            }
          : const {},
    );
  }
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
    this.barraEstilo = const BarraEstilo(),
    this.inicioEstilo = const InicioEstilo(),
  });

  /// Cómo se ven los botones de los costados de la ovejita.
  final InicioEstilo inicioEstilo;

  /// Cómo se ve la barra de abajo (base, dibujos con nombre, tamaños).
  final BarraEstilo barraEstilo;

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
  static DisenoDatos desdeJson(Map<String, dynamic> original) {
    // 'nueva': lo que cambia desde esta app (barra con dibujos, botones que
    // pasaron a la barra). La app vieja no lo lee y sigue como estaba, así
    // se publica sin esperar a que todos actualicen.
    final j = Map<String, dynamic>.from(original);
    final nueva = original['nueva'];
    if (nueva is Map) {
      for (final e in nueva.entries) {
        final viejo = j['${e.key}'];
        j['${e.key}'] = viejo is Map && e.value is Map
            ? {...viejo, ...(e.value as Map)}
            : e.value;
      }
    }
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
      inicioEstilo: inicio['estilo'] is Map
          ? InicioEstilo.desdeJson(
              Map<String, dynamic>.from(inicio['estilo'] as Map),
            )
          : const InicioEstilo(),
      barraEstilo: j['barra_estilo'] is Map
          ? BarraEstilo.desdeJson(
              Map<String, dynamic>.from(j['barra_estilo'] as Map),
            )
          : const BarraEstilo(),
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
