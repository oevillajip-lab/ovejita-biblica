import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/profile/age_group.dart';

void main() {
  test('dos partidas: niños (3 a 11) y mayores (desde 12)', () {
    expect(AgeGroup.kids3to6.saveSlot, AgeGroup.kids7to11.saveSlot);
    expect(AgeGroup.teens12to17.saveSlot, AgeGroup.adults.saveSlot);
    expect(AgeGroup.kids7to11.saveSlot, isNot(AgeGroup.teens12to17.saveSlot));
  });
}
