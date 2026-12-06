import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../../core/errores/errores.dart';
import '../../../core/resources/recursos.dart';
import '../../../core/interfaz/interfaz.dart';

/// Marca de estudio en la Biblia: un versículo (o el capítulo entero, con
/// [versiculo] = 0) con color, favorito y nota.
class MarcaBiblia {
  const MarcaBiblia({
    required this.libro,
    required this.capitulo,
    required this.versiculo,
    this.color,
    this.favorito = false,
    this.nota = '',
    required this.actualizada,
  });

  final String libro;
  final int capitulo;

  /// 0 = el capítulo entero.
  final int versiculo;
  final String? color;
  final bool favorito;
  final String nota;
  final DateTime actualizada;

  /// «JHN:3:16» (o «PSA:23:0» para el capítulo).
  String get clave => claveDe(libro, capitulo, versiculo);

  static String claveDe(String libro, int capitulo, int versiculo) =>
      '$libro:$capitulo:$versiculo';

  bool get esCapitulo => versiculo == 0;

  /// Sin nada marcado: se quita.
  bool get vacia => color == null && !favorito && nota.trim().isEmpty;

  MarcaBiblia con({String? Function()? color, bool? favorito, String? nota}) =>
      MarcaBiblia(
        libro: libro,
        capitulo: capitulo,
        versiculo: versiculo,
        color: color == null ? this.color : color(),
        favorito: favorito ?? this.favorito,
        nota: nota ?? this.nota,
        actualizada: DateTime.now(),
      );

  factory MarcaBiblia.desdeJson(Map<String, dynamic> j) => MarcaBiblia(
    libro: j['libro'] as String,
    capitulo: (j['capitulo'] as num).toInt(),
    versiculo: (j['versiculo'] as num).toInt(),
    color: j['color'] as String?,
    favorito: j['favorito'] == true,
    nota: (j['nota'] as String?) ?? '',
    actualizada:
        DateTime.tryParse('${j['actualizada']}')?.toLocal() ?? DateTime.now(),
  );

  Map<String, dynamic> aJson() => {
    'libro': libro,
    'capitulo': capitulo,
    'versiculo': versiculo,
    'color': color,
    'favorito': favorito,
    'nota': nota,
    'actualizada': actualizada.toIso8601String(),
  };
}

/// Color para marcar (contenido: assets/biblia/marcadores.json).
class ColorMarcador {
  const ColorMarcador({
    required this.id,
    required this.nombre,
    required this.fondo,
    required this.punto,
  });

  final String id;
  final String nombre;

  /// Resaltado detrás del versículo.
  final Color fondo;

  /// Círculo para elegirlo.
  final Color punto;

  static List<ColorMarcador> _lista = _porDefecto;
  static Future<void>? _carga;

  /// Los colores del contenido (o los de siempre si todavía no se bajó).
  static List<ColorMarcador> get todos => _lista;

  static Future<void> cargar() => _carga ??= _leer();

  static Future<void> _leer() async {
    try {
      final j = jsonDecode(
        await Recursos.instance.texto('assets/biblia/marcadores.json'),
      );
      final lista = [
        for (final c in (j as Map)['colores'] as List)
          ColorMarcador(
            id: (c as Map)['id'] as String,
            nombre: c['nombre'] as String,
            fondo: _hex(c['fondo'] as String),
            punto: _hex(c['punto'] as String),
          ),
      ];
      if (lista.isNotEmpty) _lista = lista;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'marca.leer');
      // Se queda con los de siempre; se reintenta la próxima vez.
      _carga = null;
    }
  }

  /// El color de una marca; si ya no existe, el primero de la lista.
  static ColorMarcador? de(String? id) {
    if (id == null) return null;
    return _lista.where((c) => c.id == id).firstOrNull ?? _lista.first;
  }

  static Color _hex(String v) =>
      Color(int.parse(v.replaceFirst('#', ''), radix: 16) | 0xFF000000);

  /// Mientras el contenido no se descargó (primera vez sin conexión).
  static List<ColorMarcador> get _porDefecto => [
    ColorMarcador(
      id: 'amarillo',
      nombre: Interfaz.t('estudio.marca.amarillo', 'Amarillo'),
      fondo: Color(0xFFFFF1A8),
      punto: Color(0xFFF4C531),
    ),
    ColorMarcador(
      id: 'verde',
      nombre: Interfaz.t('estudio.marca.verde', 'Verde'),
      fondo: Color(0xFFD5F2CF),
      punto: Color(0xFF5BAE52),
    ),
    ColorMarcador(
      id: 'celeste',
      nombre: Interfaz.t('estudio.marca.celeste', 'Celeste'),
      fondo: Color(0xFFD3EBFB),
      punto: Color(0xFF4A9FDB),
    ),
    ColorMarcador(
      id: 'rosa',
      nombre: Interfaz.t('estudio.marca.rosa', 'Rosa'),
      fondo: Color(0xFFFADCE6),
      punto: Color(0xFFE2709A),
    ),
    ColorMarcador(
      id: 'lila',
      nombre: Interfaz.t('estudio.marca.lila', 'Lila'),
      fondo: Color(0xFFE6DCF7),
      punto: Color(0xFF9572D1),
    ),
  ];
}
