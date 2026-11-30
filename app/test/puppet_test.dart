import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/core/mascot/mascot_mood.dart';
import 'package:ovejita_biblica/features/mascot/puppet/mood_look.dart';
import 'package:ovejita_biblica/features/mascot/puppet/puppet_rig.dart';
import 'package:ovejita_biblica/features/mascot/puppet/sheep_puppet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('emociones.json trae todas las emociones del juego', () {
    final data = jsonDecode(
      File('../contenido/recursos/assets/characters/emociones.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    for (final mood in MascotMood.values) {
      expect(data.containsKey(mood.name), isTrue, reason: mood.name);
    }
  });

  test('el esqueleto solo nombra huesos y piezas que existen', () {
    final a = jsonDecode(
      File('../contenido/recursos/assets/characters/ovejita/piezas/armado.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    final piezas = {for (final l in a['layers'] as List) (l as Map)['id']};
    final huesos = (a['esqueleto'] as Map<String, dynamic>);
    const especiales = {'@ojos', '@cejas', '@boca'};
    for (final item in [
      ...(a['dibujo'] as List),
      for (final h in huesos.values) ...((h as Map)['dibujo'] as List),
    ]) {
      final s = item as String;
      if (s.startsWith('#')) {
        expect(huesos.containsKey(s.substring(1)), isTrue, reason: s);
      } else if (s.startsWith('@acc:')) {
        continue;
      } else if (s.startsWith('@')) {
        expect(especiales, contains(s));
      } else {
        expect(piezas, contains(s), reason: s);
      }
    }
  });

  test('lo que tapa un accesorio existe en el armado', () async {
    final rig = await PuppetRig.load('ovejita');
    final piezas = {for (final l in rig.layers) l.id};
    final lugares = {for (final d in rig.skeleton.values) ...d.draw}
      ..addAll(rig.drawOrder);
    // Con gafas no se dibujan ojos ni cejas.
    expect(rig.covers['@acc:ojos'], containsAll(['@ojos', '@cejas']));
    for (final e in rig.covers.entries) {
      expect(lugares, contains(e.key), reason: e.key);
      for (final t in e.value) {
        expect(
          {'@ojos', '@cejas', '@boca'}.contains(t) || piezas.contains(t),
          isTrue,
          reason: t,
        );
      }
    }
  });

  for (final id in ['ovejita', 'ovejito']) {
    test('$id: todas las piezas que usa cada expresión existen', () async {
      final rig = await PuppetRig.load(id);
      for (final mood in MascotMood.values) {
        final look = MoodLook.of(mood);
        expect(
          rig.faceSizes.containsKey('ojos-${look.eyes}'),
          isTrue,
          reason: '$id ${mood.name}: ojos ${look.eyes}',
        );
        expect(
          rig.mouthSizes.containsKey(look.mouth),
          isTrue,
          reason: '$id ${mood.name}: boca ${look.mouth}',
        );
        if (look.symbol != null) {
          expect(
            rig.symbolSizes.containsKey(look.symbol),
            isTrue,
            reason: '$id ${mood.name}: ${look.symbol}',
          );
        }
      }
      expect(
        rig.faceSizes.containsKey('ojos-cerrados'),
        isTrue,
        reason: 'parpadeo',
      );
    });
  }

  testWidgets('el personaje se dibuja en todas las expresiones', (
    tester,
  ) async {
    for (final mood in MascotMood.values) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SheepPuppet(
              characterId: 'ovejito',
              mood: mood,
              talking: mood == MascotMood.idle,
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: mood.name);
    }
    await tester.pumpWidget(const SizedBox());
  });
}
