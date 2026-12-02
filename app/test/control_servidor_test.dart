import 'package:flutter_test/flutter_test.dart';

import 'package:ovejita_biblica/core/config/remote_config.dart';
import 'package:ovejita_biblica/core/economy/economy_names.dart';
import 'package:ovejita_biblica/core/modules/game_registry.dart';
import 'package:ovejita_biblica/core/profile/age_group.dart';
import 'package:ovejita_biblica/core/servidor/eventos.dart';
import 'package:ovejita_biblica/features/profile/campo_nombre.dart';

void main() {
  test('evento del servidor: etiqueta ×3 y para qué juego es', () {
    final e = Evento.desdeJson({
      'id': 1,
      'tipo': 'multiplicador',
      'juego': 'trivia',
      'multiplicador': 3,
      'titulo': 'Trivia ×3',
      'hasta': DateTime.now().add(const Duration(hours: 1)).toIso8601String(),
    });
    expect(e.etiqueta, '×3');
    expect(e.paraJuego('trivia'), isTrue);
    expect(e.paraJuego('honda'), isFalse);
    expect(e.esMaraton, isFalse);
    final medio = Evento.desdeJson({
      'id': 2,
      'tipo': 'multiplicador',
      'juego': 'todos',
      'multiplicador': 1.5,
      'hasta': '2030-01-01T00:00:00Z',
    });
    expect(medio.etiqueta, '×1,5');
    expect(medio.paraJuego('honda'), isTrue);
  });

  test('juegos con estado y «próximamente» desde el servidor', () {
    final proximo = RemoteGameEntry.fromRow({
      'id': 'pesca_nueva',
      'enabled': true,
      'age_groups': <String>[],
      'sort_order': 90,
      'estado': 'proximamente',
      'nombre': 'La pesca',
      'portada': 'assets/juegos/iconos/pesca.png',
    });
    expect(proximo.proximamente, isTrue);
    expect(proximo.disponible, isFalse);
    final config = RemoteConfig(
      mainCharacterId: 'ovejita',
      economy: EconomyNames.defaults,
      features: const {},
      games: {...RemoteConfig.defaults.games, proximo.id: proximo},
    );
    final lista = GameRegistry.proximos(
      config: config,
      ageGroup: AgeGroup.adults,
    );
    expect(lista.map((r) => r.id), ['pesca_nueva']);
    // Una fila vieja (sin estado) sigue disponible.
    final viejo = RemoteGameEntry.fromRow({
      'id': 'honda',
      'enabled': true,
      'age_groups': <String>[],
      'sort_order': 1,
    });
    expect(viejo.disponible, isTrue);
  });

  test('el nombre de jugador solo acepta letras, números, - y _', () {
    String filtrar(String t) {
      var v = TextEditingValue(text: t);
      for (final f in formatoNombreJugador) {
        v = f.formatEditUpdate(TextEditingValue.empty, v);
      }
      return v.text;
    }

    expect(filtrar('Ozz Pastor*'), 'OzzPastor');
    expect(filtrar('ñandú_7-a'), 'ñandú_7-a');
    expect(filtrar('a' * 30).length, 20);
  });
}
