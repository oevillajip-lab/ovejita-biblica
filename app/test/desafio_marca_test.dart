import 'package:flutter_test/flutter_test.dart';

import 'package:ovejita_biblica/core/ui/numeros.dart';
import 'package:ovejita_biblica/features/desafio/boton_revancha.dart';
import 'package:ovejita_biblica/features/desafio/desafio_repository.dart';
import 'package:ovejita_biblica/features/desafio/marcador_tarjeta.dart';

/// La lista de juegos de desafío, como la manda el servidor.
void _cargarJuegos() => JuegoDesafio.cargar({
  'juegos': [
    {'id': 'trivia', 'tipo': 'preguntas', 'nombre': 'Trivia'},
    {'id': 'girar', 'tipo': 'preguntas', 'nombre': '¡A girar!', 'ruleta': true},
    {'id': 'laberinto', 'nombre': 'El laberinto', 'marca': 'tiempo'},
    {'id': 'memoria', 'nombre': 'Memoria', 'marca': 'tiempo'},
    {
      'id': 'bloques',
      'nombre': 'Bloques',
      'marca': 'tiempo_extra',
      'unidad': ['línea', 'líneas'],
    },
    {
      'id': 'honda',
      'nombre': 'La honda',
      'marca': 'puntos',
      'unidad': ['punto', 'puntos'],
    },
    {
      'id': 'rebano',
      'nombre': 'Rebaño',
      'marca': 'puntos',
      'unidad': ['oveja', 'ovejas'],
    },
  ],
});

JuegoDesafio _j(String id) => JuegoDesafio.desdeId(id);

void main() {
  setUpAll(_cargarJuegos);

  test('cada juego se reconoce por su id y sabe si es minijuego', () {
    for (final j in JuegoDesafio.values) {
      expect(JuegoDesafio.desdeId(j.id), j);
    }
    expect(JuegoDesafio.values.map((j) => j.id), contains('memoria'));
    expect(_j('trivia').esMinijuego, isFalse);
    expect(_j('girar').esMinijuego, isFalse);
    expect(_j('girar').ruleta, isTrue);
    expect(_j('honda').esMinijuego, isTrue);
    expect(_j('rebano').esMinijuego, isTrue);
  });

  test('tiempos con décimas y minutos', () {
    expect(MarcaVista.tiempoTexto(35240), '35,2 s');
    expect(MarcaVista.tiempoTexto(65300), '1:05,3');
    expect(MarcaVista.tiempoTexto(600000), '10:00,0');
  });

  test('cada minijuego muestra su marca', () {
    MarcaVista m(
      int ms, {
      int puntos = 0,
      int extra = 0,
      bool completo = true,
    }) => MarcaVista({
      'ms': ms,
      'puntos': puntos,
      'extra': extra,
      'completo': completo,
    });
    expect(m(35240).texto(_j('laberinto')), '35,2 s');
    expect(m(35240, completo: false).texto(_j('memoria')), 'sin terminar');
    expect(m(125000, extra: 12).texto(_j('bloques')), '2:05,0 · 12 líneas');
    expect(m(60000, puntos: 340).texto(_j('honda')), '340 puntos');
    expect(m(60000, puntos: 12).texto(_j('rebano')), '12 ovejas');
    expect(m(60000, puntos: 1).texto(_j('rebano')), '1 oveja');
  });

  test('números largos se abrevian y entran en su lugar', () {
    expect(numeroCorto(7), '7');
    expect(numeroCorto(1250), '1.250');
    expect(numeroCorto(9999), '9.999');
    expect(numeroCorto(20000), '20 mil');
    expect(numeroCorto(12500), '12,5 mil');
    expect(numeroCorto(1250000), '1,2 M');
  });

  test('el marcador dice qué decidió y quién fue mejor en cada dato', () {
    final d = Desafio({
      'id': 4,
      'juego': 'honda',
      'estado': 'terminado',
      'resultado': 'perdi',
      'otro_nombre': 'Emmanuel',
      'mi_marca': {'ms': 60000, 'puntos': 165, 'extra': 82, 'completo': true},
      'su_marca': {'ms': 60000, 'puntos': 165, 'extra': 76, 'completo': true},
      'marcador': {
        'decidio': 'piedras',
        'filas': [
          {'id': 'puntos', 'orden': 'mas', 'yo': 165, 'otro': 165},
          {
            'id': 'piedras',
            'orden': 'menos',
            'yo': 82,
            'otro': 76,
            'mejor': 'otro',
          },
          {'id': 'pedradas', 'orden': 'info', 'yo': 40, 'otro': 40},
        ],
      },
    });
    final m = d.marcadorFinal!;
    expect(m.decidio, 'piedras');
    expect(m.filas.length, 3);
    expect(m.filas[1].mejor, 'otro');
    expect(m.filas[0].mejor, isNull);
    expect(d.marcadorCorto, '165 a 165');
    expect(motivoDe('piedras', d.juego), 'menos piedras');
    expect(motivoDe('tiempo', JuegoDesafio.trivia), 'respondió más rápido');
  });

  test(
    'revancha: solo el desafiado, del mismo juego, con cuenta regresiva',
    () {
      final ahora = DateTime(2026, 12, 2, 10);
      expect(
        BotonRevancha.texto(
          ahora.add(const Duration(hours: 23, minutes: 59)),
          ahora,
        ),
        'Revancha · 23:59',
      );
      expect(
        BotonRevancha.texto(ahora.add(const Duration(minutes: 5)), ahora),
        'Revancha · 0:05',
      );
      expect(
        BotonRevancha.texto(ahora.subtract(const Duration(hours: 1)), ahora),
        'Revancha · 0:00',
      );

      final conRevancha = EstadoDesafio(
        'jugaron',
        ahora,
        revanchaJuego: 'honda',
      );
      expect(conRevancha.revancha, _j('honda'));
      expect(const EstadoDesafio('jugaron', null).revancha, isNull);
      expect(
        const EstadoDesafio('pendiente', null, revanchaJuego: 'honda').revancha,
        isNull,
      );

      final amigo = AmigoDesafio({
        'pid': 'x',
        'estado': 'jugaron',
        'revancha_juego': 'honda',
      });
      expect(amigo.puedeRevancha(_j('honda')), isTrue);
      expect(amigo.puedeRevancha(_j('bloques')), isFalse);

      final serie = Desafio({'id': 2, 'juego': 'honda', 'revancha_de': 1});
      expect(serie.revanchaDe, 1);
      expect(serie.revanchaId, isNull);
    },
  );
}
