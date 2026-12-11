import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/config/remote_config.dart';
import 'package:ovejita_biblica/core/economy/economy_names.dart';
import 'package:ovejita_biblica/core/modules/game_registry.dart';
import 'package:ovejita_biblica/games/mas_juegos.dart';
import 'package:ovejita_biblica/games/web/juego_web.dart';

/// Los juegos web salen de la tabla games del servidor (config.web) y hablan
/// con la app por mensajes JSON.
void main() {
  RemoteGameEntry fila(String id, Map<String, dynamic> config) =>
      RemoteGameEntry.fromRow({
        'id': id,
        'enabled': true,
        'sort_order': 30,
        'config': config,
      });

  test('cada fila con config.web es un minijuego más', () {
    final config = RemoteConfig(
      mainCharacterId: 'ovejita',
      economy: EconomyNames.defaults,
      features: const {},
      games: {
        'pesca': fila('pesca', {
          'web': {
            'nombre': 'La pesca',
            'descripcion': 'Tira la red',
            'horizontal': true,
          },
        }),
        'honda': fila('honda', const {}),
      },
    );
    final juegos = juegosWeb(config);
    expect(juegos.map((j) => j.id), ['pesca']);
    final pesca = juegos.single as LevelGameModule;
    expect(pesca.displayName, 'La pesca');
    expect(pesca.description, 'Tira la red');
    expect(pesca.horizontal, isTrue);
  });

  test('la tienda de la piedra aparece si el servidor la pide', () {
    final config = RemoteConfig(
      mainCharacterId: 'ovejita',
      economy: EconomyNames.defaults,
      features: const {},
      games: {
        'honda': fila('honda', {
          'web': {'nombre': 'La honda', 'tienda': 'piedra'},
        }),
        'pesca': fila('pesca', {
          'web': {'nombre': 'La pesca'},
        }),
      },
    );
    final juegos = {
      for (final j in juegosWeb(config)) j.id: j as LevelGameModule,
    };
    expect(juegos['honda']!.shop, isTrue);
    expect(juegos['pesca']!.shop, isFalse);
  });

  test('«¡Nuevo!» hasta la fecha del servidor', () {
    expect(fila('a', {'nuevo_hasta': '2999-01-01'}).nuevo, isTrue);
    expect(fila('a', {'nuevo_hasta': '2000-01-01'}).nuevo, isFalse);
    expect(fila('a', const {}).nuevo, isFalse);
  });

  test('los mensajes del juego se leen y los rotos se ignoran', () {
    expect(mensajeDeJuegoWeb('{"tipo":"sumar","que":"pez","n":2}'), {
      'tipo': 'sumar',
      'que': 'pez',
      'n': 2,
    });
    expect(mensajeDeJuegoWeb('no es json'), isNull);
    expect(mensajeDeJuegoWeb('{"sin":"tipo"}'), isNull);
    expect(mensajeDeJuegoWeb('[1,2]'), isNull);
  });

  test('la versión web reemplaza a la de la app con el mismo id', () {
    final config = RemoteConfig(
      mainCharacterId: 'ovejita',
      economy: EconomyNames.defaults,
      features: const {},
      games: {
        'honda': fila('honda', {
          'web': {'nombre': 'Honda web', 'descripcion': 'en HTML'},
        }),
      },
    );
    final hondas = GameRegistry.todos(config).where((g) => g.id == 'honda');
    expect(hondas, hasLength(1));
    expect((hondas.single as LevelGameModule).description, 'en HTML');
  });

  test(
    'juegos de una fecha: se ven solo entre visible_desde y visible_hasta',
    () {
      expect(fila('a', const {}).enFecha, isTrue);
      expect(
        fila('a', {
          'visible_desde': '2000-01-01',
          'visible_hasta': '2999-01-01',
        }).enFecha,
        isTrue,
      );
      expect(fila('a', {'visible_hasta': '2000-01-01'}).enFecha, isFalse);
      expect(fila('a', {'visible_desde': '2999-01-01'}).enFecha, isFalse);
    },
  );
}
