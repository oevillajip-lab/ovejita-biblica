import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/currency/currency_definition.dart';
import 'package:ovejita_biblica/core/config/remote_config.dart';
import 'package:ovejita_biblica/core/modules/game_registry.dart';
import 'package:ovejita_biblica/core/profile/age_group.dart';

void main() {
  test('un juego activo aparece para su rango de edad', () {
    final games = GameRegistry.available(
      config: RemoteConfig.defaults,
      ageGroup: AgeGroup.kids3to6,
    );
    expect(games.map((g) => g.id), contains('memoria'));
  });

  test('un juego apagado en el servidor no aparece', () {
    const config = RemoteConfig(
      mainCharacterId: 'ovejita',
      currency: CurrencyDefinition.pasos,
      features: {},
      games: {
        'memoria': RemoteGameEntry(
          id: 'memoria',
          enabled: false,
          ageGroups: {AgeGroup.kids3to6},
          sortOrder: 10,
        ),
      },
    );
    final games = GameRegistry.available(
      config: config,
      ageGroup: AgeGroup.kids3to6,
    );
    expect(games, isEmpty);
  });

  test('un juego infantil no aparece para adultos', () {
    final games = GameRegistry.available(
      config: RemoteConfig.defaults,
      ageGroup: AgeGroup.adults,
    );
    expect(games.map((g) => g.id), isNot(contains('memoria')));
  });
}
