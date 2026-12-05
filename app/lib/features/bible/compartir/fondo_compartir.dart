import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errores/errores.dart';
import '../../../core/resources/recursos.dart';
import '../../../core/ui/disposicion/diseno_datos.dart';
import '../../../core/interfaz/interfaz.dart';

/// Cómo se arma el fondo de la imagen para compartir un versículo. Vive en
/// el servidor (contenido/recursos/assets/compartir/compartir.json): el
/// dibujo de la marca, cuántas veces se repite, qué tan suave y de qué
/// tamaño. Se cambia sin compilar.
class FondoCompartir {
  FondoCompartir({
    this.color = const Color(0xFFFFFFFF),
    this.marca,
    this.cantidad = 26,
    this.opacidad = 0.07,
    this.tamanoMin = 26,
    this.tamanoMax = 58,
    this.giroMax = 30,
    String? textoAbajo,
  }) : textoAbajo =
           textoAbajo ??
           Interfaz.t(
             'compartir.fondo_compartir.ovi_aventura_biblica',
             'Ovi: aventura bíblica',
           );

  /// Color de fondo.
  final Color color;

  /// El dibujo de la marca ya listo para pintar (null: el logo de la app).
  final ui.Image? marca;

  /// Cuántas veces se repite la marca.
  final int cantidad;

  /// Qué tan visible (0 = nada, 1 = entera). Apenas: 0.05 a 0.10.
  final double opacidad;
  final double tamanoMin;
  final double tamanoMax;

  /// Giro máximo de cada marca, en grados, para un lado o el otro.
  final double giroMax;

  /// Texto al lado del logo de abajo (vacío: solo el logo).
  final String textoAbajo;

  static const _archivo = 'assets/compartir/compartir.json';

  /// El logo que trae la app, por si el del servidor no está.
  static const logoApp = 'assets/branding/logo.png';

  /// Lee el archivo y prepara el dibujo. Si algo falla queda lo de siempre
  /// (fondo blanco y el logo de la app), nunca deja de compartir.
  static Future<FondoCompartir> cargar() async {
    var j = const <String, dynamic>{};
    try {
      final d = jsonDecode(await Recursos.instance.texto(_archivo));
      if (d is Map<String, dynamic>) j = d;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'compartir.fondo');
    }
    final clave = j['marca'] is String ? j['marca'] as String : logoApp;
    double numero(String k, double si) =>
        j[k] is num ? (j[k] as num).toDouble() : si;
    return FondoCompartir(
      color: DisenoDatos.colorDe(j['fondo']) ?? const Color(0xFFFFFFFF),
      marca: await _imagen(clave),
      cantidad: numero('cantidad', 26).round().clamp(0, 200),
      opacidad: numero('opacidad', 0.07).clamp(0.0, 1.0),
      tamanoMin: numero('tamano_min', 26),
      tamanoMax: numero('tamano_max', 58),
      giroMax: numero('giro_max', 30),
      textoAbajo: j['texto_abajo'] is String
          ? j['texto_abajo'] as String
          : Interfaz.t(
              'compartir.fondo_compartir.ovi_aventura_biblica_2',
              'Ovi: aventura bíblica',
            ),
    );
  }

  /// El dibujo [clave] (servidor o teléfono); si no está, el logo de la app.
  static Future<ui.Image?> _imagen(String clave) async {
    Future<ui.Image> decodificar(Uint8List datos) async {
      final codec = await ui.instantiateImageCodec(datos, targetWidth: 256);
      return (await codec.getNextFrame()).image;
    }

    try {
      return await decodificar(await Recursos.instance.bytes(clave));
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'compartir.marca');
    }
    try {
      final d = await rootBundle.load(logoApp);
      return await decodificar(d.buffer.asUint8List());
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'compartir.logo');
      return null;
    }
  }
}

/// La marca repetida al azar, apenas visible (siempre igual para el mismo
/// versículo: misma [semilla]).
class MosaicoMarca extends CustomPainter {
  MosaicoMarca(this.fondo, this.semilla);

  final FondoCompartir fondo;
  final int semilla;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(fondo.color, BlendMode.src);
    final marca = fondo.marca;
    if (marca == null || fondo.cantidad == 0) return;
    final rnd = math.Random(semilla);
    final pincel = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(0, 0, 0, fondo.opacidad);
    final origen = Rect.fromLTWH(
      0,
      0,
      marca.width.toDouble(),
      marca.height.toDouble(),
    );
    final proporcion = marca.height / marca.width;
    // Repartidas en una grilla con desorden: cubren todo sin amontonarse.
    final columnas = math.max(1, math.sqrt(fondo.cantidad).round());
    final filas = (fondo.cantidad / columnas).ceil();
    final celdaX = size.width / columnas;
    final celdaY = size.height / filas;
    for (var i = 0; i < fondo.cantidad; i++) {
      final ancho =
          fondo.tamanoMin +
          rnd.nextDouble() * math.max(0, fondo.tamanoMax - fondo.tamanoMin);
      final cx = (i % columnas + 0.2 + rnd.nextDouble() * 0.6) * celdaX;
      final cy = (i ~/ columnas + 0.2 + rnd.nextDouble() * 0.6) * celdaY;
      final giro = (rnd.nextDouble() * 2 - 1) * fondo.giroMax * math.pi / 180;
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(giro);
      canvas.drawImageRect(
        marca,
        origen,
        Rect.fromCenter(
          center: Offset.zero,
          width: ancho,
          height: ancho * proporcion,
        ),
        pincel,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(MosaicoMarca old) =>
      old.fondo != fondo || old.semilla != semilla;
}
