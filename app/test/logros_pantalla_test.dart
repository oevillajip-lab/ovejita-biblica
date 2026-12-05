import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/features/achievements/logros_datos.dart';

Map<String, dynamic> _logro(
  String id,
  String grupo, {
  int valor = 0,
  int meta = 10,
  bool ganado = false,
  Object? orden,
  bool oculto = false,
  String cuenta = 'zonas',
}) => {
  'id': id,
  'grupo': grupo,
  'nombre': id,
  'valor': valor,
  'meta': meta,
  'ganado': ganado,
  'cuenta': cuenta,
  'orden': ?orden,
  if (oculto) 'oculto': true,
};

void main() {
  final estado = LogrosEstado.fromJson({
    'grupos': [
      {'id': 'a', 'nombre': 'A'},
      {'id': 'b', 'nombre': 'B', 'orden': -1},
      {'id': 'c', 'nombre': 'C', 'oculto': true},
    ],
    'logros': [
      _logro('a1', 'a', ganado: true, valor: 10),
      _logro('a2', 'a', valor: 2),
      _logro('a3', 'a', valor: 8),
      _logro('a4', 'a', ganado: true, valor: 10, orden: -1),
      _logro('b1', 'b', oculto: true),
      _logro('b2', 'b', valor: 1, cuenta: 'correctas'),
      _logro('c1', 'c'),
    ],
  });

  test('sin «pantalla» se ve como siempre: cada uno en su lugar', () {
    final v = estado.vista(const LogrosPantalla());
    // El grupo b va primero por su orden; c está oculto; b1 también.
    expect([for (final (g, _) in v.secciones) g.id], ['b', 'a']);
    expect([for (final l in v.enGrupos) l.id], ['b2', 'a4', 'a1', 'a2', 'a3']);
    expect(v.vitrina, isEmpty);
  });

  test('ganados juntos en la vitrina y los que faltan, más cerca primero', () {
    final v = estado.vista(
      LogrosPantalla.desdeJson({
        'ganados': 'juntos',
        'orden': 'cerca_primero',
      }),
    );
    expect([for (final (_, l) in v.vitrina) l.id], ['a4', 'a1']);
    expect([for (final l in v.enGrupos) l.id], ['b2', 'a3', 'a2']);
  });

  test('ganados al final de su grupo', () {
    final v = estado.vista(LogrosPantalla.desdeJson({'ganados': 'al_final'}));
    expect([for (final l in v.enGrupos) l.id], ['b2', 'a2', 'a3', 'a4', 'a1']);
  });

  test('«¡A jugar!» va al destino del logro o al de lo que cuenta', () {
    final p = LogrosPantalla.desdeJson({
      'acciones': {'zonas': 'aventura', 'correctas': 'trivia', 'malo': 3},
    });
    final logros = {for (final l in estado.logros) l.id: l};
    expect(p.accionDe(logros['a2']!), 'aventura');
    expect(p.accionDe(logros['b2']!), 'trivia');
    final propio = Logro.fromJson({
      ..._logro('x', 'a'),
      'accion': 'zona:egipto',
    });
    expect(p.accionDe(propio), 'zona:egipto');
  });

  test('valores raros se acomodan', () {
    final p = LogrosPantalla.desdeJson({
      'vista': 'otra',
      'columnas': 40,
      'tamano': 2,
      'ganados': 'x',
    });
    expect(p.vista, 'camino');
    expect(p.columnas, 5);
    expect(p.tamano, 40);
    expect(p.ganados, 'en_su_lugar');
  });

  test('logros.json del contenido: su pantalla se lee y lleva a destinos', () {
    final j =
        jsonDecode(
              File(
                '../contenido/recursos/assets/logros/logros.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    final p = LogrosPantalla.desdeJson(j['pantalla']);
    for (final l in j['logros'] as List) {
      final logro = Logro.fromJson(Map<String, dynamic>.from(l as Map));
      expect(
        p.accionDe(logro),
        isNotNull,
        reason: '${logro.id} no tiene a dónde llevar',
      );
    }
  });
}
