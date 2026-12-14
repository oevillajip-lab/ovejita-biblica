// Las secciones del armario: cómo se usa cada una, qué se ve de espaldas
// y cómo se agrupan en pestañas. Todo se define en secciones.json.
part of '../accessory_catalog.dart';

/// Sección de las medallas: se ganan jugando, no se eligen ni se visten.
const seccionMedalla = 'medalla';

/// Sección de los tesoros (paloma con olivo, pergamino…): también se ganan.
const seccionTesoro = 'tesoro';

/// Cómo se usa una sección del armario (secciones.json, campo "modo").
enum ModoSeccion {
  /// Se dibuja encima del personaje, enganchado a su hueso (`@acc:<id>` en
  /// piezas/armado.json): gorros, gafas, bufandas, bolsos.
  encima,

  /// Reemplaza una pieza del cuerpo (`pieza`): las túnicas reemplazan la
  /// panza; con `piezas` del accesorio, también los brazos.
  reemplaza,

  /// En la mano: encima, con punto de agarre y balanceo.
  mano,

  /// En el suelo, al lado del personaje.
  suelo,

  /// El estante de fondo donde se muestran los tesoros.
  estante,

  /// Tesoros: no se visten, se ponen en los lugares del estante.
  tesoro;

  static ModoSeccion de(Object? v) => switch (v) {
    'reemplaza' => reemplaza,
    'mano' => mano,
    'suelo' => suelo,
    'estante' => estante,
    'tesoro' => tesoro,
    _ => encima,
  };

  /// Se lleva puesto (se dibuja con el personaje).
  bool get vestido => this == encima || this == reemplaza || this == mano;
}

/// Qué se ve de un accesorio cuando el personaje está de espaldas.
enum VistaEspalda {
  /// Su imagen de espaldas (si no tiene, no se ve).
  propia,

  /// La de frente, espejada (gorros redondos, bastones).
  espejo,

  /// No se ve (gafas).
  oculto;

  static VistaEspalda de(Object? v) => switch (v) {
    'propia' => propia,
    'oculto' => oculto,
    _ => espejo,
  };
}

/// Una pestaña del armario. Casi siempre es una sección sola, pero varias
/// pueden compartirla: así «Accesorios» junta alas, mano y suelo sin que
/// ninguna pierda su lugar en el cuerpo. Se arma desde secciones.json.
class PestanaArmario {
  const PestanaArmario({
    required this.id,
    required this.name,
    required this.texto,
    required this.secciones,
  });

  final String id;
  final String name;
  final String texto;

  /// Las secciones que se ven en esta pestaña, en el orden de la lista.
  final List<String> secciones;
}

/// Un grupo de secciones que comparten pestaña (la lista `grupos` de
/// secciones.json): le da nombre y texto a la pestaña.
class GrupoSecciones {
  const GrupoSecciones(this.id, this.name, {this.texto = ''});

  final String id;
  final String name;
  final String texto;

  factory GrupoSecciones.desdeJson(Map<String, dynamic> j) => GrupoSecciones(
    j['id'] as String,
    (j['nombre'] as String?) ?? j['id'] as String,
    texto: (j['texto'] as String?) ?? '',
  );
}

/// Una sección del armario: todo se define en secciones.json, así que sumar
/// una sección nueva (guantes, bolsos...) no requiere compilar.
class AccessorySlot {
  const AccessorySlot(
    this.id,
    this.name, {
    this.modo = ModoSeccion.encima,
    this.espalda = VistaEspalda.espejo,
    this.pieza,
    this.caja = const [0, 0, 0, 0],
    this.agarre,
    this.balanceo = 0,
    this.tapa = const {},
    this.visible = true,
    this.texto = '',
    this.escena = const {},
    this.grupo,
  });

  final String id;
  final String name;
  final ModoSeccion modo;
  final VistaEspalda espalda;

  /// Pieza del cuerpo que reemplaza (modo reemplaza).
  final String? pieza;

  /// Cuánto se agranda la pieza reemplazada: [izq, arriba, der, abajo].
  final List<double> caja;

  /// Agarre y balanceo por defecto (modo mano).
  final List<double>? agarre;
  final double balanceo;

  /// Lo que no se dibuja cuando hay algo puesto acá (@ojos, @cejas o piezas).
  final Set<String> tapa;

  /// Tiene pestaña en el armario.
  final bool visible;

  /// Pestaña que comparte con otras secciones (ver `grupos` en
  /// secciones.json). Sin grupo, la sección es su propia pestaña.
  final String? grupo;

  /// Explicación de la sección (se ve en el armario).
  final String texto;

  /// Ubicación en la escena (suelo y estante): ver secciones.json.
  final Map<String, dynamic> escena;

  double num_(String k, double defecto) =>
      (escena[k] as num?)?.toDouble() ?? defecto;

  factory AccessorySlot.desdeJson(Map<String, dynamic> j) => AccessorySlot(
    j['id'] as String,
    (j['nombre'] as String?) ?? j['id'] as String,
    modo: ModoSeccion.de(j['modo']),
    espalda: VistaEspalda.de(j['espalda']),
    pieza: j['pieza'] as String?,
    caja: Accessory._numeros(j['caja'], 4) ?? const [0, 0, 0, 0],
    agarre: Accessory._numeros(j['agarre'], 2),
    balanceo: (j['balanceo'] as num?)?.toDouble() ?? 0,
    tapa: {...?(j['tapa'] as List?)?.whereType<String>()},
    visible: j['visible'] != false,
    texto: (j['texto'] as String?) ?? '',
    grupo: switch (j['grupo']) {
      final String g when g.isNotEmpty => g,
      _ => null,
    },
    escena: switch (j['escena']) {
      final Map m => Map<String, dynamic>.from(m),
      _ => const {},
    },
  );
}
