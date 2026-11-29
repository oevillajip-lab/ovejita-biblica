import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/features/bible/bible_repository.dart';
import 'package:ovejita_biblica/features/roulette/roulette_category.dart';
import 'package:ovejita_biblica/features/roulette/roulette_wheel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('la Biblia tiene los 66 libros y se puede leer Juan 3:16', () async {
    final repo = BibleRepository();
    final books = await repo.books();
    expect(books, hasLength(66));
    expect(books.where((b) => b.newTestament), hasLength(27));
    final john3 = await repo.chapter('JOH', 3);
    final v16 = john3.firstWhere((v) => v.number == 16);
    expect(v16.text, contains('Dios'));
    expect(await repo.chapter('JOH', 99), isEmpty);
  });

  test('la ruleta elige la categoría que queda bajo la flecha', () {
    final slice = 2 * math.pi / RouletteCategory.all.length;
    // La primera porción empieza en la flecha y sigue en sentido horario:
    // con un giro mínimo hacia atrás queda la primera; hacia adelante, la última.
    expect(RouletteWheel.categoryAt(-0.01).id, RouletteCategory.all.first.id);
    expect(RouletteWheel.categoryAt(0.01).id, RouletteCategory.all.last.id);
    // Girando una porción hacia atrás, queda la segunda.
    expect(
      RouletteWheel.categoryAt(-slice - 0.01).id,
      RouletteCategory.all[1].id,
    );
    // Vueltas completas no cambian el resultado.
    expect(
      RouletteWheel.categoryAt(4 * math.pi - 0.01).id,
      RouletteCategory.all.first.id,
    );
  });
}
