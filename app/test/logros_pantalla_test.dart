import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/features/achievements/logros_datos.dart';

/// «Mis logros» se arma con lo que dice `pantalla` en logros.json. Esta
/// prueba cuida que lo que se publica sea el camino en zigzag y no la lista
/// de texto, y que lo que lee la app sea lo que está escrito ahí.
void main() {
  final crudo = jsonDecode(
    File('../contenido/recursos/assets/logros/logros.json').readAsStringSync(),
  );
  final pantalla = LogrosPantalla.desdeJson(
    (crudo as Map)['pantalla'] as Object?,
  );

  test('los logros se muestran como camino, no como lista de texto', () {
    expect(pantalla.vista, 'camino');
  });

  test('cada logro va en su lugar del camino, no apilado en una vitrina', () {
    expect(pantalla.ganados, 'en_su_lugar');
  });

  test('la marca de mitad de camino viene prendida y con su texto', () {
    expect(pantalla.mitad, isTrue);
    expect(pantalla.mitadTexto, isNotEmpty);
  });

  test('un valor que no existe no rompe la pantalla', () {
    final raro = LogrosPantalla.desdeJson({'vista': 'cualquier_cosa'});
    expect(raro.vista, 'camino');
  });

  test('sin «mitad» la marca queda apagada', () {
    expect(LogrosPantalla.desdeJson(const {}).mitad, isFalse);
  });
}
