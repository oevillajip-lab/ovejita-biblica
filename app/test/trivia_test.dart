import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/profile/age_group.dart';
import 'package:ovejita_biblica/features/achievements/achievements_screen.dart';
import 'package:ovejita_biblica/games/trivia/trivia_module.dart';
import 'package:ovejita_biblica/games/trivia/trivia_repository.dart';

void main() {
  test('la pregunta del servidor se lee sin respuesta', () {
    final q = TriviaQuestion.fromJson({
      'id': 3,
      'question': '¿Quién construyó el arca?',
      'options': ['Noé', 'Moisés', 'David', 'Pedro'],
      'reference': 'Génesis 6',
    });
    expect(q.id, 3);
    expect(q.options, hasLength(4));
  });

  test('la respuesta del servidor trae Pasos y saldo', () {
    final a = TriviaAnswer.fromJson({
      'ok': true,
      'correct': true,
      'correct_index': 0,
      'steps_awarded': 10,
      'balance': 40,
    });
    expect(a.correct, isTrue);
    expect(a.stepsAwarded, 10);
    expect(a.balance, 40);
  });

  test('la trivia es para 7-11, jóvenes y adultos', () {
    expect(
      const TriviaModule().supportedAgeGroups,
      isNot(contains(AgeGroup.kids3to6)),
    );
    expect(const TriviaModule().supportedAgeGroups, contains(AgeGroup.adults));
  });

  test('los logros se cuentan con las estadísticas', () {
    const stats = TriviaStats(correct: 12, bestStreak: 3, stepsTotal: 120);
    final done = achievements
        .where((a) => stats.valueFor(a.kind) >= a.goal)
        .length;
    expect(done, 4);
  });
}
