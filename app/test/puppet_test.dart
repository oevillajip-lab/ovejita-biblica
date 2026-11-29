import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/core/mascot/mascot_mood.dart';
import 'package:ovejita_biblica/features/mascot/puppet/mood_look.dart';
import 'package:ovejita_biblica/features/mascot/puppet/puppet_rig.dart';
import 'package:ovejita_biblica/features/mascot/puppet/sheep_puppet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
