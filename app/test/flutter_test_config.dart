import 'dart:async';

import 'package:ovejita_biblica/core/content/juegos_datos.dart';
import 'package:ovejita_biblica/core/content/personajes.dart';
import 'package:ovejita_biblica/core/resources/recursos.dart';

/// En las pruebas, los recursos del servidor se leen directo de la carpeta
/// contenido/recursos del repositorio, y se cargan los mismos datos que el
/// juego lee al abrir.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Recursos.instance.usarCarpeta('../contenido/recursos');
  await Future.wait([Personajes.load(), JuegosDatos.load()]);
  await testMain();
}
