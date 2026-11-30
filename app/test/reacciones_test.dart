import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/mascot/mascot_mood.dart';
import 'package:ovejita_biblica/core/mascot/reacciones.dart';

void main() {
  final datos = jsonDecode(
    File('../contenido/recursos/assets/characters/reacciones.json')
        .readAsStringSync(),
  ) as Map<String, dynamic>;
  setUpAll(() => Reacciones.usarDatos(datos));

  test('las caras de reacciones.json existen', () {
    final nombres = {for (final m in MascotMood.values) m.name};
    for (final v in (datos['por_estrellas'] as Map).values) {
      expect(nombres, contains(v));
    }
    expect(nombres, contains(datos['despierta']));
  });

  test('triste si pierde, feliz si gana, sorprendida si es perfecto', () {
    expect(Reacciones.porEstrellas(0), MascotMood.sad);
    expect(Reacciones.porEstrellas(1), MascotMood.sad);
    expect(Reacciones.porEstrellas(2), MascotMood.happy);
    expect(Reacciones.porEstrellas(3), MascotMood.surprised);
  });

  test('duerme de 21 a 6', () {
    DateTime a(int h) => DateTime(2026, 11, 30, h, 15);
    expect(Reacciones.esHoraDeDormir(a(21)), isTrue);
    expect(Reacciones.esHoraDeDormir(a(23)), isTrue);
    expect(Reacciones.esHoraDeDormir(a(2)), isTrue);
    expect(Reacciones.esHoraDeDormir(a(5)), isTrue);
    expect(Reacciones.esHoraDeDormir(a(6)), isFalse);
    expect(Reacciones.esHoraDeDormir(a(14)), isFalse);
    expect(Reacciones.esHoraDeDormir(a(20)), isFalse);
  });
}
