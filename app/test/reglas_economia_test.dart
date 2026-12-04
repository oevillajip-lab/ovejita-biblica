import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/economy/reglas_economia.dart';
import 'package:ovejita_biblica/core/offline/lamparas.dart';
import 'package:ovejita_biblica/core/progress/player_level.dart';

void main() {
  tearDown(() => PlayerLevel.base = 100);

  test('lámparas y niveles se leen de app_config.economia', () {
    final r = ReglasEconomia.fromJson({
      'lamparas': {'max': 8, 'recarga_min': 20},
      'niveles': {'base': 50},
    });
    expect(r.lamparasMax, 8);
    expect(r.recargaSegundos, 1200);
    expect(r.nivelBase, 50);
    expect(ReglasEconomia.fromJson(const {}).lamparasMax, 5);
  });

  test(
    'los niveles siguen la base del servidor (igual que level_for_steps)',
    () {
      expect(const PlayerLevel(4199).level, 6);
      expect(const PlayerLevel(4200).level, 7);
      PlayerLevel.base = 50;
      expect(const PlayerLevel(2100).level, 7);
      expect(PlayerLevel.startOf(7), 2100);
    },
  );

  test('el tope y la recarga de lámparas los puede cambiar el servidor', () {
    final l = Lamparas();
    l.delServidor(3, 600, tope: 8, segundos: 1200);
    expect(l.maximo, 8);
    expect(l.recarga, 1200);
    expect(l.cantidad, 3);
  });
}
