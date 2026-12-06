import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/features/adventure/adventure_map.dart';
import 'package:ovejita_biblica/features/adventure/camino_zona.dart';

/// Un mundo por capas: fondo liso, camino que dibuja la app y dibujos
/// puestos por datos. Las paradas se reparten solas sobre el camino, así
/// agregar una desde el servidor no obliga a tocar la imagen.
void main() {
  group('camino', () {
    test('sin dos puntos no hay camino y la zona se dibuja como siempre', () {
      expect(CaminoZona.leer(null), isNull);
      expect(CaminoZona.leer([]), isNull);
      expect(
        CaminoZona.leer([
          [0.1, 0.9],
        ]),
        isNull,
      );
    });

    test('descarta los puntos mal escritos', () {
      final c = CaminoZona.leer([
        [0.0, 1.0],
        'basura',
        [0.5],
        [1.0, 0.0],
      ]);
      expect(c, isNotNull);
      expect(c!.puntos.length, 2);
    });

    test('recorta los puntos que se van de la imagen', () {
      final c = CaminoZona.leer([
        [-3, 0.5],
        [9, 0.5],
      ])!;
      expect(c.puntos.first.$1, 0.0);
      expect(c.puntos.last.$1, 1.0);
    });

    test('el principio y el final son los extremos del camino', () {
      final c = CaminoZona.leer([
        [0.0, 1.0],
        [1.0, 0.0],
      ])!;
      expect(c.en(0).$1, closeTo(0.0, 0.001));
      expect(c.en(1).$1, closeTo(1.0, 0.001));
    });

    test('reparte parejo por largo, no por tramo', () {
      // Primer tramo corto, segundo largo: el punto del medio tiene que
      // caer en el segundo tramo, no en la unión.
      final c = CaminoZona.leer([
        [0.0, 0.0],
        [0.1, 0.0],
        [1.0, 0.0],
      ])!;
      expect(c.en(0.5).$1, closeTo(0.5, 0.001));
    });

    test('la primera parada va al principio y la última al final', () {
      final c = CaminoZona.leer([
        [0.0, 1.0],
        [1.0, 0.0],
      ])!;
      final lugares = c.repartir(5);
      expect(lugares.length, 5);
      expect(lugares.first.$1, closeTo(0.0, 0.001));
      expect(lugares.last.$1, closeTo(1.0, 0.001));
      expect(lugares[2].$1, closeTo(0.5, 0.001));
    });

    test('una sola parada va al medio', () {
      final c = CaminoZona.leer([
        [0.0, 0.0],
        [1.0, 0.0],
      ])!;
      expect(c.repartir(1).single.$1, closeTo(0.5, 0.001));
    });

    test('sin paradas no se rompe', () {
      final c = CaminoZona.leer([
        [0.0, 0.0],
        [1.0, 0.0],
      ])!;
      expect(c.repartir(0), isEmpty);
    });
  });

  group('zona por capas', () {
    Map<String, dynamic> zona(String extra) => jsonDecode('''
      {"id": "prueba", "nombre": "Prueba", "referencia": "Gn 1",
       "ancho": 1000, "alto": 1800, $extra
       "paradas": [
         {"titulo": "Una", "libro": "GEN", "capitulo": 1},
         {"titulo": "Dos", "libro": "GEN", "capitulo": 2},
         {"titulo": "Tres", "libro": "GEN", "capitulo": 3}
       ]}
    ''') as Map<String, dynamic>;

    test('las paradas sin x ni y se acomodan sobre el camino', () {
      final z = MapZone.fromJson(
        zona(
          '"fondo": "mapa/fondos/pasto.webp", '
          '"camino": [[0.1, 0.9], [0.9, 0.1]],',
        ),
      );
      expect(z.porCapas, isTrue);
      expect(z.ready, isTrue, reason: 'el fondo alcanza para estar lista');
      expect(z.stops.first.x, closeTo(0.1, 0.001));
      expect(z.stops.last.x, closeTo(0.9, 0.001));
      expect(z.stops[1].x, closeTo(0.5, 0.001));
    });

    test('agregar una parada no mueve el principio ni el final', () {
      const camino = '"camino": [[0.1, 0.9], [0.9, 0.1]],';
      final tres = MapZone.fromJson(zona('"fondo": "f.webp", $camino'));
      final cuatro = MapZone.fromJson(
        jsonDecode('''
          {"id": "p", "nombre": "P", "referencia": "Gn 1",
           "ancho": 1000, "alto": 1800, "fondo": "f.webp", $camino
           "paradas": [
             {"titulo": "1", "libro": "GEN", "capitulo": 1},
             {"titulo": "2", "libro": "GEN", "capitulo": 2},
             {"titulo": "3", "libro": "GEN", "capitulo": 3},
             {"titulo": "4", "libro": "GEN", "capitulo": 4}
           ]}
        ''') as Map<String, dynamic>,
      );
      expect(cuatro.stops.length, 4);
      expect(cuatro.stops.first.x, closeTo(tres.stops.first.x, 0.001));
      expect(cuatro.stops.last.x, closeTo(tres.stops.last.x, 0.001));
    });

    test('un mundo pintado de siempre sigue usando sus x e y', () {
      final z = MapZone.fromJson(
        jsonDecode('''
          {"id": "eden", "nombre": "Edén", "referencia": "Gn 1",
           "imagen": "mapa/zonas/eden.webp", "ancho": 1000, "alto": 1800,
           "paradas": [{"titulo": "Luz", "libro": "GEN", "capitulo": 1,
                        "x": 0.675, "y": 0.87}]}
        ''') as Map<String, dynamic>,
      );
      expect(z.porCapas, isFalse);
      expect(z.camino, isNull);
      expect(z.stops.single.x, 0.675);
      expect(z.stops.single.y, 0.87);
    });
  });

  group('dibujos del mapa', () {
    test('se descarta el dibujo incompleto y se queda el bueno', () {
      final lista = MapIcono.lista([
        {'x': 0.5, 'y': 0.5},
        {
          'imagen': 'mapa/iconos/arbol.webp',
          'x': 0.2,
          'y': 0.4,
          'ancho': 0.1,
          'alto': 0.08,
        },
        'basura',
      ]);
      expect(lista.length, 1);
      expect(lista.single.imagen, 'mapa/iconos/arbol.webp');
    });

    test('el dibujo se apoya en el piso salvo que se diga otra cosa', () {
      final ic = MapIcono.lista([
        {'imagen': 'a.webp', 'x': 0.5, 'y': 0.5, 'ancho': 0.1, 'alto': 0.1},
      ]).single;
      expect(ic.ancla, 0.75);
      expect(ic.orden, 0);
      expect(ic.voltear, isFalse);
    });

    test('se pintan por orden y, a igual orden, los de arriba atrás', () {
      final z = MapZone.fromJson(
        jsonDecode('''
          {"id": "p", "nombre": "P", "referencia": "Gn 1", "fondo": "f.webp",
           "ancho": 1000, "alto": 1800,
           "camino": [[0.1, 0.9], [0.9, 0.1]],
           "iconos": [
             {"imagen": "abajo.webp", "x": 0.5, "y": 0.9, "ancho": 0.1, "alto": 0.1},
             {"imagen": "arriba.webp", "x": 0.5, "y": 0.2, "ancho": 0.1, "alto": 0.1},
             {"imagen": "encima.webp", "x": 0.5, "y": 0.5, "ancho": 0.1, "alto": 0.1, "orden": 5}
           ],
           "paradas": [{"titulo": "1", "libro": "GEN", "capitulo": 1}]}
        ''') as Map<String, dynamic>,
      );
      expect(z.iconosEnOrden.map((i) => i.imagen).toList(), [
        'arriba.webp',
        'abajo.webp',
        'encima.webp',
      ]);
    });
  });
}
