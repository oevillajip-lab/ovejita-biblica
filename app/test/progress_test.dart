import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/progress/player_level.dart';
import 'package:ovejita_biblica/core/settings/app_preferences.dart';
import 'package:ovejita_biblica/games/trivia/trivia_repository.dart';

void main() {
  test('los niveles coinciden con la fórmula del servidor', () {
    expect(const PlayerLevel(0).level, 1);
    expect(const PlayerLevel(99).level, 1);
    expect(const PlayerLevel(100).level, 2);
    expect(const PlayerLevel(300).level, 3);
    expect(const PlayerLevel(1000).level, 5);
    expect(const PlayerLevel(200).progress, closeTo(0.5, 0.001));
    expect(const PlayerLevel(250).toNext, 50);
  });

  test('la respuesta trae los puntos', () {
    final a = TriviaAnswer.fromJson({
      'correct': true,
      'correct_index': 1,
      'steps_awarded': 10,
      'balance': 20,
      'points_awarded': 12,
      'points': 112,
      'streak': 2,
    });
    expect(a.pointsAwarded, 12);
    expect(a.points, 112);
    expect(a.streak, 2);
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
