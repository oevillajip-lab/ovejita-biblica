import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/features/stop_games/games/bloques_game.dart';
import 'package:ovejita_biblica/features/stop_games/games/figura_game.dart';
import 'package:ovejita_biblica/features/stop_games/games/honda_game.dart';
import 'package:ovejita_biblica/features/stop_games/games/laberinto_game.dart';
import 'package:ovejita_biblica/features/stop_games/games/salta_game.dart';
import 'package:ovejita_biblica/features/stop_games/games/toca_game.dart';
import 'package:ovejita_biblica/features/stop_games/games/viajera_game.dart';

void main() {
  void run(
    int s, {
    required int level,
    int espigas = 0,
    int talentos = 0,
    int lamps = 0,
  }) {}
  for (final (name, build) in <(String, Widget Function())>[
    ('bloques', () => BloquesGame(level: 1, onFinish: (_) {})),
    (
      'honda',
      () => HondaGame(
        level: 1,
        onFinish: (_) {},
        showIntro: false,
        startLevel: 7,
        stoneTier: 3,
      ),
    ),
    ('toca', () => TocaGame(level: 1, onFinish: (_) {})),
    (
      'figura',
      () =>
          FiguraGame(ageLevel: 1, startLevel: 2, onRun: run, showIntro: false),
    ),
    (
      'viajera',
      () =>
          ViajeraGame(ageLevel: 1, startLevel: 3, onRun: run, showIntro: false),
    ),
    (
      'salta',
      () => SaltaGame(ageLevel: 1, startLevel: 3, onRun: run, showIntro: false),
    ),
    (
      'laberinto',
      () => LaberintoGame(
        ageLevel: 1,
        startLevel: 3,
        onRun: run,
        showIntro: false,
      ),
    ),
  ]) {
    testWidgets('el juego $name arranca y corre sin errores', (t) async {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: build())));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      for (var i = 0; i < 60; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      final touch = find.byType(GestureDetector).evaluate().isNotEmpty
          ? find.byType(GestureDetector).first
          : find.byType(Listener).first;
      await t.tap(touch, warnIfMissed: false);
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
