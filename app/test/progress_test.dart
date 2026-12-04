import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/economy/economy_names.dart';
import 'package:ovejita_biblica/core/mascot/mascot.dart';
import 'package:ovejita_biblica/core/progress/player_level.dart';
import 'package:ovejita_biblica/core/settings/app_preferences.dart';
import 'package:ovejita_biblica/features/missions/missions_repository.dart';
import 'package:ovejita_biblica/games/trivia/trivia_repository.dart';

void main() {
  test('los niveles coinciden con la fórmula del servidor', () {
    expect(const PlayerLevel(0).level, 1);
    expect(const PlayerLevel(199).level, 1);
    expect(const PlayerLevel(200).level, 2);
    expect(const PlayerLevel(600).level, 3);
    expect(const PlayerLevel(2000).level, 5);
    expect(const PlayerLevel(400).progress, closeTo(0.5, 0.001));
    expect(const PlayerLevel(500).toNext, 100);
  });

  test('la respuesta trae los Pasos y los totales', () {
    final a = TriviaAnswer.fromJson({
      'correct': true,
      'correct_index': 1,
      'steps_awarded': 12,
      'streak': 2,
      'steps': 112,
      'espigas': 5,
      'talentos': 0,
    });
    expect(a.stepsAwarded, 12);
    expect(a.streak, 2);
    expect(a.totals, {'steps': 112, 'espigas': 5, 'talentos': 0});
  });

  test('nombres de nivel, y estrellas después del último', () {
    const names = EconomyNames.defaults;
    expect(names.levelName(1), 'Semillita');
    expect(names.levelName(4), 'Aprendiz');
    expect(names.levelName(11), 'Siervo fiel de oro');
    expect(names.levelName(12), 'Siervo fiel de oro ★');
    expect(names.levelName(14), 'Siervo fiel de oro ★★★');
  });

  test('la panza se vacía con el tiempo', () {
    final fed = DateTime(2026, 11, 29, 8);
    final m = Mascot(
      userId: 'u',
      characterId: 'ovejita',
      name: 'Ovi',
      hunger: 10,
      lastFedAt: fed,
    );
    // Sube 5 por hora (regla por defecto, la misma del servidor).
    expect(m.hungerAt(fed), 10);
    expect(m.hungerAt(fed.add(const Duration(hours: 10))), 60);
    expect(m.hungerAt(fed.add(const Duration(days: 3))), 100);
    const lenta = HungerRules(perHour: 4);
    expect(m.hungerAt(fed.add(const Duration(hours: 10)), lenta), 50);
  });

  test('misión: se puede cobrar solo si está cumplida y sin cobrar', () {
    DailyMission m(int p, bool c) => DailyMission(
      id: 'x',
      kind: 'feed',
      title: 't',
      goal: 2,
      progress: p,
      claimed: c,
      rewardSteps: 10,
      rewardEspigas: 1,
      rewardTalentos: 1,
    );
    expect(m(1, false).claimable, isFalse);
    expect(m(2, false).claimable, isTrue);
    expect(m(2, true).claimable, isFalse);
  });

  test('las preferencias empiezan activadas y se pueden apagar', () async {
    final p = AppPreferences.memory();
    expect(p.notifications, isTrue);
    await p.setNotifications(false);
    await p.setMusic(false);
    expect(p.notifications, isFalse);
    expect(p.music, isFalse);
    expect(p.sounds, isTrue);
  });
}
