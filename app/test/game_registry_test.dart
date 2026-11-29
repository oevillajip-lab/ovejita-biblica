import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/economy/economy_names.dart';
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
      economy: EconomyNames.defaults,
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

  test('un juego limitado por el servidor a niños no aparece para adultos', () {
    const config = RemoteConfig(
      mainCharacterId: 'ovejita',
      economy: EconomyNames.defaults,
      features: {},
      games: {
        'memoria': RemoteGameEntry(
          id: 'memoria',
          enabled: true,
          ageGroups: {AgeGroup.kids3to6},
          sortOrder: 10,
        ),
      },
    );
    final games = GameRegistry.available(
      config: config,
      ageGroup: AgeGroup.adults,
    );
    expect(games.map((g) => g.id), isNot(contains('memoria')));
  });

  test('3 a 6 años no tiene trivia; memoria y rompecabezas son para todos', () {
    final kids = GameRegistry.available(
      config: RemoteConfig.defaults,
      ageGroup: AgeGroup.kids3to6,
    ).map((g) => g.id);
    expect(kids, isNot(contains('trivia')));
    final adults = GameRegistry.available(
      config: RemoteConfig.defaults,
      ageGroup: AgeGroup.adults,
    ).map((g) => g.id);
    expect(adults, containsAll(['memoria', 'rompecabezas', 'trivia']));
  });
}
