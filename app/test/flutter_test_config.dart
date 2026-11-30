import 'dart:async';

import 'package:ovejita_biblica/core/resources/recursos.dart';

/// En las pruebas, los recursos del servidor se leen directo de la carpeta
/// contenido/recursos del repositorio.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Recursos.instance.usarCarpeta('../contenido/recursos');
  await testMain();
}
