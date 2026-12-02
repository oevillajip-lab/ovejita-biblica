import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/core/profile/age_group.dart';
import 'package:ovejita_biblica/core/ui/glifo.dart';

void main() {
  testWidgets('todos los íconos del juego se dibujan (sin íconos genéricos)', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Wrap(children: [for (final g in Glifo.values) GlifoIcon(g)]),
        ),
      ),
    );
    await t.pump();
    expect(find.byType(GlifoIcon), findsNWidgets(Glifo.values.length));
    expect(t.takeException(), isNull);
  });

  test('dos partidas: niños (3 a 11) y mayores (desde 12)', () {
    expect(AgeGroup.kids3to6.saveSlot, AgeGroup.kids7to11.saveSlot);
    expect(AgeGroup.teens12to17.saveSlot, AgeGroup.adults.saveSlot);
    expect(AgeGroup.kids7to11.saveSlot, isNot(AgeGroup.teens12to17.saveSlot));
  });
}
