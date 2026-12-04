import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/profile/age_group.dart';
import 'package:ovejita_biblica/features/achievements/logros_datos.dart';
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

  test('la trivia es para 7-11, jóvenes y adultos', () {
    expect(
      const TriviaModule().supportedAgeGroups,
      isNot(contains(AgeGroup.kids3to6)),
    );
    expect(const TriviaModule().supportedAgeGroups, contains(AgeGroup.adults));
  });

  test('los logros del servidor se agrupan y marcan lo nuevo', () {
    final e = LogrosEstado.fromJson({
      'grupos': [
        {'id': 'aventura', 'nombre': 'Aventura'},
        {'id': 'preguntas', 'nombre': 'Preguntas'},
      ],
      'nuevos': ['c1'],
      'logros': [
        {
          'id': 'c1',
          'grupo': 'preguntas',
          'nombre': 'Primera',
          'meta': 1,
          'valor': 3,
          'ganado': true,
        },
        {
          'id': 'z1',
          'grupo': 'aventura',
          'nombre': 'Zona',
          'meta': 1,
          'valor': 0,
          'ganado': false,
        },
        {'id': 'x', 'grupo': 'nuevo_grupo', 'nombre': 'Suelto', 'meta': 2},
      ],
    });
    final g = e.porGrupo();
    expect(
      [for (final (gr, _) in g) gr.nombre],
      ['Aventura', 'Preguntas', 'Otros'],
    );
    expect(g.first.$1.medalla, 'assets/logros/aventura.png');
    expect(e.nuevos, ['c1']);
    expect(e.logros.last.valor, 0);
  });
}
