import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ovejita_biblica/core/content/historias.dart';
import 'package:ovejita_biblica/core/offline/partidas_pendientes.dart';
import 'package:ovejita_biblica/core/offline/sesion_guardada.dart';
import 'package:ovejita_biblica/core/ui/aviso_conexion.dart';

PartidaPendiente _partida(String id, {String kind = 'parada'}) =>
    PartidaPendiente(
      id: id,
      kind: kind,
      startedAt: DateTime.utc(2026, 11, 30, 10),
      finishedAt: DateTime.utc(2026, 11, 30, 10, 2),
      data: {'stop_index': 3, 'stars': 2},
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Partidas sin conexión', () {
    test('se guardan, se leen iguales y se borran las enviadas', () async {
      await PartidasPendientes.add('u1', _partida('a'));
      await PartidasPendientes.add('u1', _partida('b', kind: 'biblia'));
      var list = await PartidasPendientes.load('u1');
      expect(list.map((p) => p.id), ['a', 'b']);
      expect(list.first.kind, 'parada');
      expect(list.first.data['stars'], 2);
      expect(list.first.startedAt, DateTime.utc(2026, 11, 30, 10));
      expect(list.first.finishedAt, DateTime.utc(2026, 11, 30, 10, 2));

      await PartidasPendientes.remove('u1', {'a'});
      list = await PartidasPendientes.load('u1');
      expect(list.map((p) => p.id), ['b']);
    });

    test('cada jugador tiene las suyas', () async {
      await PartidasPendientes.add('u1', _partida('a'));
      expect(await PartidasPendientes.load('u2'), isEmpty);
    });

    test('los ids no se repiten', () {
      final ids = {for (var i = 0; i < 500; i++) PartidaPendiente.newId()};
      expect(ids.length, 500);
    });
  });

  test('se pueden sacar partes de la copia de la sesión', () async {
    await SesionGuardada.merge('u1', {
      'perfil': 1,
      'pantalla:rebano': {'viejo': true},
    });
    await SesionGuardada.quitar('u1', (k) => k.startsWith('pantalla:'));
    final s = await SesionGuardada.load('u1');
    expect(s, {'perfil': 1});
  });

  test('guardados al mismo tiempo no se pisan', () async {
    await Future.wait([
      SesionGuardada.merge('u1', {'save': 1}),
      SesionGuardada.merge('u1', {'lamparas': 2}),
      PartidasPendientes.add('u1', _partida('a')),
      PartidasPendientes.add('u1', _partida('b')),
    ]);
    final s = await SesionGuardada.load('u1');
    expect(s?['save'], 1);
    expect(s?['lamparas'], 2);
    expect((await PartidasPendientes.load('u1')).length, 2);
  });

  test('la sesión guardada junta las partes', () async {
    await SesionGuardada.merge('u1', {
      'perfil': {'name': 'Ana'},
    });
    await SesionGuardada.merge('u1', {
      'save': {'stops_done': 4},
    });
    final s = await SesionGuardada.load('u1');
    expect(s?['perfil'], {'name': 'Ana'});
    expect(s?['save'], {'stops_done': 4});
    expect(await SesionGuardada.load('u2'), isNull);
  });

  test('una historia pide su fondo y todos sus personajes', () {
    const h = Historia('zona-1', 'Prueba', 'assets/escenas/a.png', [
      Momento('Hola'),
      Momento('Soy Noé', quien: 'noe'),
      Momento('Otro lugar', quien: 'noe', fondo: 'assets/escenas/b.png'),
    ]);
    expect(h.recursos, {
      'assets/escenas/a.png',
      'assets/escenas/b.png',
      'assets/personajes/noe.png',
    });
  });

  testWidgets('el aviso de premio pendiente se ve sin descargas', (t) async {
    await t.pumpWidget(
      const MaterialApp(home: Scaffold(body: PremioPendienteAviso())),
    );
    expect(find.textContaining('Recibirás tu premio'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
  });
}
