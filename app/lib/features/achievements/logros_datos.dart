import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/errores/errores.dart';
import '../../core/premios/premio.dart';
import '../../core/resources/recursos.dart';
import '../../core/interfaz/interfaz.dart';

/// Logros que manda el servidor (función logros_estado). La lista, las metas
/// y los premios viven en contenido/recursos/assets/logros/logros.json; el
/// servidor cuenta, da y paga. Esta pantalla solo muestra.
class Logro {
  const Logro({
    required this.id,
    required this.grupo,
    required this.nombre,
    required this.texto,
    required this.meta,
    required this.valor,
    required this.premio,
    required this.ganado,
    this.regalo = const Premio(),
    this.medalla,
    this.premioNombre,
    this.premioImagen,
    this.cuenta = '',
    this.accion,
    this.orden,
    this.oculto = false,
  });

  /// Qué se cuenta (zonas, correctas, amigos...): elige a dónde lleva
  /// «¡A jugar!» si el logro no trae su propia [accion].
  final String cuenta;

  /// A dónde lleva «¡A jugar!» (cualquier destino: aventura, trivia,
  /// zona:egipto...). Null: el de su [cuenta] en la pantalla.
  final String? accion;

  /// Lugar dentro de su grupo (null: como viene en la lista).
  final num? orden;

  /// No se muestra (el servidor igual lo cuenta y lo da).
  final bool oculto;

  /// Cuánto lleva, de 0 a 1.
  double get avance => (valor / meta).clamp(0, 1).toDouble();

  final String id;
  final String grupo;
  final String nombre;
  final String texto;
  final int meta;
  final int valor;

  /// Talentos del premio (lo de siempre).
  final int premio;
  final bool ganado;

  /// El premio completo: talentos, espigas, lámparas y accesorios.
  final Premio regalo;

  /// Imagen propia del logro (null: la del grupo).
  final String? medalla;

  /// Premio que no son talentos (un accesorio, una prenda): su nombre y su
  /// dibujo, los dos del servidor. Mientras el logro falta se ve en silueta;
  /// quien lo entrega es el servidor.
  final String? premioNombre;
  final String? premioImagen;

  factory Logro.fromJson(Map<String, dynamic> j) {
    final regalo = Premio.desdeJson(j['premio']);
    return Logro(
      id: (j['id'] as String?) ?? '',
      grupo: (j['grupo'] as String?) ?? '',
      nombre: (j['nombre'] as String?) ?? '',
      texto: (j['texto'] as String?) ?? '',
      meta: ((j['meta'] as num?)?.toInt() ?? 1).clamp(1, 1 << 30),
      valor: (j['valor'] as num?)?.toInt() ?? 0,
      premio: regalo.talentos,
      ganado: j['ganado'] == true,
      regalo: regalo,
      medalla: j['medalla'] as String?,
      premioNombre: j['premio_nombre'] as String?,
      premioImagen: j['premio_imagen'] as String?,
      cuenta: (j['cuenta'] as String?) ?? '',
      accion: j['accion'] is String && (j['accion'] as String).isNotEmpty
          ? j['accion'] as String
          : null,
      orden: j['orden'] is num ? j['orden'] as num : null,
      oculto: j['oculto'] == true,
    );
  }
}

class LogroGrupo {
  const LogroGrupo(
    this.id,
    this.nombre,
    this.medalla, {
    this.orden,
    this.oculto = false,
  });

  final String id;
  final String nombre;

  /// Lugar del grupo (null: como viene en la lista).
  final num? orden;

  /// El grupo entero no se muestra.
  final bool oculto;

  /// Medalla del grupo: la propia o `assets/logros/<id>.png`.
  final String medalla;

  factory LogroGrupo.fromJson(Map<String, dynamic> j) {
    final id = (j['id'] as String?) ?? '';
    return LogroGrupo(
      id,
      (j['nombre'] as String?) ?? id,
      (j['medalla'] as String?) ?? 'assets/logros/$id.png',
      orden: j['orden'] is num ? j['orden'] as num : null,
      oculto: j['oculto'] == true,
    );
  }
}

class LogrosEstado {
  const LogrosEstado({
    this.grupos = const [],
    this.logros = const [],
    this.nuevos = const [],
  });

  final List<LogroGrupo> grupos;
  final List<Logro> logros;

  /// Ids que el servidor acaba de dar al abrir.
  final List<String> nuevos;

  factory LogrosEstado.fromJson(Object? datos) {
    if (datos is! Map) return const LogrosEstado();
    List<Map<String, dynamic>> lista(Object? l) => [
      for (final x in (l is List ? l : const []))
        if (x is Map) Map<String, dynamic>.from(x),
    ];
    return LogrosEstado(
      grupos: [for (final g in lista(datos['grupos'])) LogroGrupo.fromJson(g)],
      logros: [for (final l in lista(datos['logros'])) Logro.fromJson(l)],
      nuevos: [
        for (final n
            in (datos['nuevos'] is List ? datos['nuevos'] as List : const []))
          '$n',
      ],
    );
  }

  /// Los logros en el orden de sus grupos (y dentro, como vienen).
  List<(LogroGrupo, List<Logro>)> porGrupo() {
    final vistos = <String>{};
    final salida = <(LogroGrupo, List<Logro>)>[];
    for (final g in grupos) {
      final suyos = logros.where((l) => l.grupo == g.id).toList();
      vistos.add(g.id);
      if (suyos.isNotEmpty) salida.add((g, suyos));
    }
    // Logros de un grupo que no está en la lista: igual se muestran.
    final sueltos = logros.where((l) => !vistos.contains(l.grupo)).toList();
    if (sueltos.isNotEmpty) {
      salida.add((
        LogroGrupo(
          '',
          Interfaz.t('achievements.logros_datos.otros', 'Otros'),
          'assets/logros/otros.png',
        ),
        sueltos,
      ));
    }
    return salida;
  }

  /// Todos los grupos que se ven, cada uno con sus logros visibles en el
  /// orden de la pantalla: uno por botón, sin recortar ni plegar.
  List<(LogroGrupo, List<Logro>)> gruposVisibles(LogrosPantalla pantalla) {
    final salida = <(LogroGrupo, List<Logro>)>[];
    for (final (g, l) in _ordenarPorLugar(porGrupo(), (x) => x.$1.orden)) {
      if (g.oculto) continue;
      final ordenados = _ordenarPorLugar(l, (x) => x.orden);
      final visibles = ordenados.where((x) => !x.oculto).toList();
      if (visibles.isNotEmpty) salida.add((g, visibles));
    }
    return salida;
  }

  /// Lo que se muestra, como lo pide [pantalla]: los ganados juntos en la
  /// vitrina (si van juntos) y los grupos con sus logros en orden.
  LogrosVista vista(LogrosPantalla pantalla) {
    final grupos = [
      for (final (g, l) in _ordenarPorLugar(porGrupo(), (x) => x.$1.orden))
        if (!g.oculto) (g, _ordenarPorLugar(l, (x) => x.orden)),
    ];
    final vitrina = <(LogroGrupo, Logro)>[];
    final secciones = <(LogroGrupo, List<Logro>, bool)>[];
    for (final (g, logros) in grupos) {
      final visibles = logros.where((l) => !l.oculto).toList();
      final ganados = visibles.where((l) => l.ganado).toList();
      var faltan = visibles.where((l) => !l.ganado).toList();
      if (pantalla.orden == 'cerca_primero') {
        faltan = _ordenarPorLugar(faltan, (l) => -l.avance);
      }
      final List<Logro> suyos;
      switch (pantalla.ganados) {
        case 'juntos':
          vitrina.addAll([for (final l in ganados) (g, l)]);
          suyos = faltan;
        case 'al_final':
          suyos = [...faltan, ...ganados];
        default:
          suyos = pantalla.orden == 'cerca_primero'
              ? [...ganados, ...faltan]
              : visibles;
      }
      if (suyos.isNotEmpty) {
        // Empezado: algo ganado o algo en marcha.
        final empezado = visibles.any((l) => l.ganado || l.avance > 0);
        secciones.add((g, suyos, empezado));
      }
    }
    return LogrosVista(
      vitrina: vitrina,
      secciones: _recortar(secciones, pantalla.soloAlcanzados),
    );
  }

  /// Deja los grupos empezados y el primero que todavía no: así se ve a
  /// dónde se va, sin la lista entera de lo que falta.
  static List<(LogroGrupo, List<Logro>)> _recortar(
    List<(LogroGrupo, List<Logro>, bool)> todas,
    bool soloAlcanzados,
  ) {
    if (!soloAlcanzados) {
      return [for (final (g, l, _) in todas) (g, l)];
    }
    final out = <(LogroGrupo, List<Logro>)>[];
    var yaMostreUnoSinEmpezar = false;
    for (final (g, l, empezado) in todas) {
      if (empezado) {
        out.add((g, l));
      } else if (!yaMostreUnoSinEmpezar) {
        out.add((g, l));
        yaMostreUnoSinEmpezar = true;
      }
    }
    return out;
  }

  /// Ordena por el número que da [lugar]; sin número quedan como venían.
  static List<T> _ordenarPorLugar<T>(List<T> lista, num? Function(T) lugar) {
    final conIndice = [for (final (i, x) in lista.indexed) (i, x)];
    conIndice.sort((a, b) {
      final la = lugar(a.$2) ?? a.$1;
      final lb = lugar(b.$2) ?? b.$1;
      final c = la.compareTo(lb);
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
    return [for (final (_, x) in conIndice) x];
  }
}

/// Lo que va en la pantalla: los ganados juntos (si van juntos) y los grupos.
class LogrosVista {
  const LogrosVista({required this.vitrina, required this.secciones});

  final List<(LogroGrupo, Logro)> vitrina;
  final List<(LogroGrupo, List<Logro>)> secciones;

  /// Todos los que se ven en los grupos, en orden.
  List<Logro> get enGrupos => [for (final (_, l) in secciones) ...l];
}

/// Cómo se ve la pantalla de logros. Vive en logros.json, «pantalla», y se
/// cambia sin compilar.
@immutable
class LogrosPantalla {
  const LogrosPantalla({
    this.vista = 'camino',
    this.columnas = 3,
    this.tamano = 78,
    this.ganados = 'en_su_lugar',
    this.orden = 'grupos',
    this.mitad = false,
    this.mitadTexto = '',
    this.bajar = true,
    this.resumen = true,
    this.botonJugar = true,
    this.acciones = const {},
    this.soloAlcanzados = true,
    this.plegado = true,
  });

  /// 'camino' (medallas en zigzag), 'lista' (tarjetas con su avance y
  /// «¡A jugar!») o 'grilla' (medallas en columnas).
  final String vista;

  /// Columnas de la grilla.
  final int columnas;

  /// Tamaño de las medallas.
  final double tamano;

  /// Los ganados: 'en_su_lugar', 'juntos' (todos arriba en una vitrina) o
  /// 'al_final' (al final de su grupo).
  final String ganados;

  /// 'grupos' (como vienen) o 'cerca_primero' (los que faltan, primero los
  /// que están más cerca de lograrse).
  final String orden;

  /// En el camino, una marca a mitad del grupo («¡Mitad del camino!»).
  final bool mitad;

  /// Lo que dice esa marca (vacío: el texto de siempre).
  final String mitadTexto;

  /// Al entrar baja solo hasta el primer logro que falta.
  final bool bajar;

  /// El cuadro de arriba con nivel, pasos, talentos y racha.
  final bool resumen;

  /// Los que faltan tienen «¡A jugar!» para ir a lograrlos.
  final bool botonJugar;

  /// A dónde lleva «¡A jugar!» según lo que cuenta el logro.
  final Map<String, String> acciones;

  /// Solo se ven los grupos empezados, más el siguiente. Con 33 mundos,
  /// mostrarlos todos abiertos es un scroll interminable.
  final bool soloAlcanzados;

  /// Cada grupo arranca cerrado y se abre al tocarlo. Queda abierto el
  /// primero que tenga algo pendiente.
  final bool plegado;

  /// A dónde lleva «¡A jugar!» para [l] (null: no lleva a ningún lado).
  String? accionDe(Logro l) => l.accion ?? acciones[l.cuenta];

  factory LogrosPantalla.desdeJson(Object? datos) {
    if (datos is! Map) return const LogrosPantalla();
    final j = Map<String, dynamic>.from(datos);
    String uno(String clave, List<String> validos, String si) =>
        validos.contains(j[clave]) ? j[clave] as String : si;
    return LogrosPantalla(
      vista: uno('vista', ['camino', 'lista', 'grilla'], 'camino'),
      columnas: j['columnas'] is num
          ? (j['columnas'] as num).toInt().clamp(2, 5)
          : 3,
      tamano: j['tamano'] is num
          ? (j['tamano'] as num).toDouble().clamp(40, 140)
          : 78,
      ganados: uno('ganados', [
        'en_su_lugar',
        'juntos',
        'al_final',
      ], 'en_su_lugar'),
      orden: uno('orden', ['grupos', 'cerca_primero'], 'grupos'),
      mitad: j['mitad'] is Map && (j['mitad'] as Map)['mostrar'] != false,
      mitadTexto: j['mitad'] is Map && (j['mitad'] as Map)['texto'] is String
          ? (j['mitad'] as Map)['texto'] as String
          : '',
      bajar: j['bajar'] != false,
      soloAlcanzados: j['solo_alcanzados'] != false,
      plegado: j['plegado'] != false,
      resumen: j['resumen'] != false,
      botonJugar: j['boton_jugar'] != false,
      acciones: {
        if (j['acciones'] is Map)
          for (final e in (j['acciones'] as Map).entries)
            if (e.value is String && (e.value as String).isNotEmpty)
              '${e.key}': e.value as String,
      },
    );
  }

  /// Lee «pantalla» de logros.json (del teléfono, del servidor o del APK).
  static Future<LogrosPantalla> cargar() async {
    try {
      final j = jsonDecode(
        await Recursos.instance.texto('assets/logros/logros.json'),
      );
      return LogrosPantalla.desdeJson(j is Map ? j['pantalla'] : null);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'logros.pantalla');
      return const LogrosPantalla();
    }
  }
}
