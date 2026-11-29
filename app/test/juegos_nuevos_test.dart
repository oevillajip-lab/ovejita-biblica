import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/features/stop_games/games/bloques_game.dart';
import 'package:ovejita_biblica/features/stop_games/games/honda_game.dart';
import 'package:ovejita_biblica/features/stop_games/games/oveja_game.dart';
import 'package:ovejita_biblica/features/stop_games/games/toca_game.dart';

void main() {
  for (final (name, build) in <(String, Widget Function(void Function(int)))>[
    ('bloques', (f) => BloquesGame(level: 1, onFinish: f)),
    ('honda', (f) => HondaGame(level: 1, onFinish: f)),
    ('toca', (f) => TocaGame(level: 1, onFinish: f)),
    ('oveja', (f) => OvejaGame(level: 1, onFinish: f)),
  ]) {
    testWidgets('el juego $name arranca y corre sin errores', (t) async {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: build((_) {}))));
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.tap(find.byType(GestureDetector).first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
