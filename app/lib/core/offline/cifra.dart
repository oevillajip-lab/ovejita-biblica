import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'cifra_partes.dart';

/// Cifrado de lo que el juego guarda en el teléfono y no se debe leer a
/// simple vista (las preguntas sin conexión con sus respuestas).
///
/// No es un secreto: la app necesita la llave para jugar sin internet, así
/// que alguien muy hábil podría encontrarla. Sirve para que abrir el archivo
/// no muestre nada; lo que importa (premios, ranking) lo corrige el
/// servidor.
///
/// Formato: «OVQ1» + 16 bytes al azar + datos comprimidos con gzip y
/// mezclados con HMAC-SHA256(llave, al azar + contador).
abstract final class Cifra {
  static const _marca = [0x4F, 0x56, 0x51, 0x31]; // OVQ1
  static final _azar = math.Random.secure();

  /// La llave, armada por partes (no está escrita entera en ningún lado).
  static List<int> get _llave {
    final mezcla = <int>[
      for (var i = 0; i < CifraPartes.a.length; i++)
        CifraPartes.a[i] ^ CifraPartes.b[i % CifraPartes.b.length],
      ...utf8.encode(CifraPartes.c),
    ];
    return sha256.convert(mezcla).bytes;
  }

  static Uint8List _mezclar(List<int> datos, List<int> semilla) {
    final hmac = Hmac(sha256, _llave);
    final salida = Uint8List(datos.length);
    var bloque = <int>[];
    for (var i = 0; i < datos.length; i++) {
      if (i % 32 == 0) {
        final n = i ~/ 32;
        bloque = hmac.convert([
          ...semilla,
          (n >> 24) & 0xFF,
          (n >> 16) & 0xFF,
          (n >> 8) & 0xFF,
          n & 0xFF,
        ]).bytes;
      }
      salida[i] = datos[i] ^ bloque[i % 32];
    }
    return salida;
  }

  /// Texto (JSON) cifrado.
  static Uint8List cifrar(String texto) {
    final semilla = List<int>.generate(16, (_) => _azar.nextInt(256));
    final comprimido = gzip.encode(utf8.encode(texto));
    return Uint8List.fromList([
      ..._marca,
      ...semilla,
      ..._mezclar(comprimido, semilla),
    ]);
  }

  /// El texto de un archivo de [cifrar]. Si no es de este formato, falla.
  static String descifrar(List<int> datos) {
    if (datos.length < 20 ||
        datos[0] != _marca[0] ||
        datos[1] != _marca[1] ||
        datos[2] != _marca[2] ||
        datos[3] != _marca[3]) {
      throw const FormatException('No es un archivo cifrado del juego');
    }
    final semilla = datos.sublist(4, 20);
    return utf8.decode(gzip.decode(_mezclar(datos.sublist(20), semilla)));
  }
}
