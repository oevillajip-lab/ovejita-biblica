import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/core/theme/app_style.dart';
import 'package:ovejita_biblica/core/ui/disposicion/barra_abajo.dart';
import 'package:ovejita_biblica/core/ui/disposicion/diseno_datos.dart';

/// Los botones que la app sabe abrir (features/home/partes/destinos.dart).
const _conocidos = {
  'armario',
  'tesoros',
  'gestos',
  'rebano',
  'album',
  'historias',
  'biblia',
  'amigos',
  'desafios',
  'jugar',
  'aventura',
  'misiones',
  'logros',
  'avisos',
  'perfil',
  'temas',
  'ajustes',
};

void main() {
  test(
    'diseno.json del contenido se lee y solo nombra botones que existen',
    () async {
      await DisenoDatos.cargar();
      final d = DisenoDatos.instancia.value;
      // Un id propio vale si el archivo dice a dónde lleva (accion).
      bool vale(String id) =>
          _conocidos.contains(id) || d.botones[id]?.accion != null;
      for (final id in [...d.izquierda, ...d.derecha, ...d.barra]) {
        expect(vale(id), isTrue, reason: id);
      }
      for (final id in d.arriba) {
        expect(id == 'ayuda' || vale(id), isTrue, reason: id);
      }
      const partes = {'espigas', 'talentos', 'lamparas', 'panza', 'estante'};
      for (final o in d.ocultar) {
        expect(partes, contains(o), reason: o);
      }
      expect(d.barra, contains('jugar'));
      for (final b in d.botones.values) {
        final imagen = b.imagen;
        if (imagen != null) {
          expect(
            File('../contenido/recursos/$imagen').existsSync(),
            isTrue,
            reason: imagen,
          );
        }
      }
    },
  );

  test('lo que falta en el archivo queda como el diseño de la app', () {
    final d = DisenoDatos.desdeJson({
      'barra': ['jugar', 'amigos'],
      'botones': {
        'jugar': {'titulo': 'Juegos', 'color': 'verde'},
        'amigos': {'color': '#123456'},
      },
      'relleno': {'ovejita_paseando': false},
    });
    expect(d.barra, ['jugar', 'amigos']);
    expect(d.izquierda, DisenoDatos.porDefecto.izquierda);
    expect(d.derecha, DisenoDatos.porDefecto.derecha);
    expect(d.botones['jugar']?.titulo, 'Juegos');
    expect(d.botones['jugar']?.color, PlayfulColors.green);
    expect(d.botones['amigos']?.color, const Color(0xFF123456));
    expect(d.ovejitaPaseando, isFalse);
    expect(d.altoParaOvejita, DisenoDatos.porDefecto.altoParaOvejita);
  });

  test('un color mal escrito se ignora', () {
    expect(DisenoDatos.colorDe('fucsia'), isNull);
    expect(DisenoDatos.colorDe('#12'), isNull);
    expect(DisenoDatos.colorDe(3), isNull);
  });

  test('arriba, ocultar y botones que llevan a otro lado o se esconden', () {
    final d = DisenoDatos.desdeJson({
      'inicio': {
        'arriba': ['avisos', 'evento'],
        'ocultar': ['panza', 'estante'],
      },
      'botones': {
        'evento': {
          'titulo': 'Navidad',
          'imagen': 'assets/x.png',
          'accion': 'zona:belen',
        },
        'gestos': {'oculto': true},
      },
    });
    expect(d.arriba, ['avisos', 'evento']);
    expect(d.ocultar, {'panza', 'estante'});
    expect(d.botones['evento']!.accion, 'zona:belen');
    expect(d.botones['gestos']!.oculto, isTrue);
    expect(
      DisenoDatos.desdeJson(const {}).arriba,
      DisenoDatos.arribaPorDefecto,
    );
  });

  test('barra_estilo: base, dibujos con nombre y tamaños dentro de rango', () {
    final d = DisenoDatos.desdeJson({
      'barra_estilo': {
        'fondo': 'assets/barra/base.png',
        'con_nombre': true,
        'alto': 500,
        'alto_jugar': 64,
        'aro': false,
      },
    });
    expect(d.barraEstilo.fondo, 'assets/barra/base.png');
    expect(d.barraEstilo.conNombre, isTrue);
    expect(d.barraEstilo.alto, 80);
    expect(d.barraEstilo.altoJugar, 64);
    expect(d.barraEstilo.latido, isTrue);
    expect(d.barraEstilo.aro, isFalse);
    final nada = DisenoDatos.desdeJson(const {}).barraEstilo;
    expect(nada.fondo, isNull);
    expect(nada.conNombre, isFalse);
  });

  testWidgets('la barra con dibujos con nombre no pone texto y rebota', (
    tester,
  ) async {
    var tocado = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: BarraAbajo(
            estilo: const BarraEstilo(conNombre: true),
            botones: [
              BotonBarra(
                titulo: 'Amigos',
                icono: const SizedBox.square(dimension: 26),
                color: Colors.blue,
                soloDibujo: true,
                alTocar: () => tocado++,
              ),
              BotonBarra(
                titulo: 'A jugar',
                icono: const SizedBox.square(dimension: 34),
                color: Colors.orange,
                destacado: true,
                soloDibujo: true,
                alTocar: () {},
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Amigos'), findsNothing);
    expect(find.bySemanticsLabel('Amigos'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Amigos'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tocado, 1);
  });

  test('la base de bloques llena el ancho sin estirarlos de más', () {
    // Bloques de 2:1 en una barra de 400 × 50: entran 4 justos.
    expect(BaseDeBloques.cuantos(400, 50, 2), 4);
    // 430 de ancho: siguen 4 (cada uno apenas más ancho, sin huecos).
    expect(BaseDeBloques.cuantos(430, 50, 2), 4);
    expect(BaseDeBloques.cuantos(0, 50, 2), 1);
    final d = DisenoDatos.desdeJson({
      'barra_estilo': {'bloque': 'assets/b.png', 'filas': 9},
    });
    expect(d.barraEstilo.bloque, 'assets/b.png');
    expect(d.barraEstilo.filas, 3);
  });

  test('la app nueva lee «nueva» encima y la vieja no se entera', () {
    final d = DisenoDatos.desdeJson({
      'barra': ['amigos', 'desafios', 'jugar'],
      'inicio': {
        'izquierda': ['armario', 'rebano'],
        'arriba': ['ayuda'],
      },
      'nueva': {
        'barra': ['amigos', 'rebano', 'jugar'],
        'inicio': {
          'izquierda': ['armario'],
        },
        'barra_estilo': {
          'imagenes': {'amigos': 'assets/barra/amigos.png', 'malo': 3},
        },
      },
    });
    expect(d.barra, ['amigos', 'rebano', 'jugar']);
    expect(d.izquierda, ['armario']);
    // Lo que «nueva» no toca queda como estaba.
    expect(d.arriba, ['ayuda']);
    expect(d.barraEstilo.imagenes, {'amigos': 'assets/barra/amigos.png'});
  });

  test('franja de bloques fina, ¡A jugar! al mismo nivel y latidos', () {
    final e = DisenoDatos.desdeJson({
      'barra_estilo': {
        'bloque_alto': 38,
        'bloque_filas': 9,
        'levantar_jugar': 0,
        'fuerza_jugar': 0.12,
        'fuerza_todos': 5,
      },
    }).barraEstilo;
    expect(e.bloqueAlto, 38);
    expect(e.bloqueFilas, 3);
    expect(e.levantarJugar, 0);
    expect(e.fuerzaJugar, 0.12);
    expect(e.fuerzaTodos, 0.2);
    final nada = DisenoDatos.desdeJson(const {}).barraEstilo;
    expect(nada.bloqueAlto, isNull);
    expect(nada.levantarJugar, 0.3);
  });

  test(
    'inicio.estilo: medallones con tamaño dentro de rango y de la nueva',
    () {
      final d = DisenoDatos.desdeJson({
        'nueva': {
          'inicio': {
            'estilo': {
              'tamano': 500,
              'imagenes': {'armario': 'assets/inicio/armario.png', 'x': ''},
            },
          },
        },
      });
      expect(d.inicioEstilo.tamano, 120);
      expect(d.inicioEstilo.imagenes, {'armario': 'assets/inicio/armario.png'});
      expect(d.inicioEstilo.conMedallones, isTrue);
      final nada = DisenoDatos.desdeJson(const {}).inicioEstilo;
      expect(nada.conMedallones, isFalse);
      expect(nada.tamano, 0);
    },
  );

  test(
    'el diseño publicado trae un medallón por cada botón de los costados',
    () {
      final j = jsonDecode(
        File('../contenido/recursos/assets/diseno/diseno.json')
            .readAsStringSync(),
      );
      final d = DisenoDatos.desdeJson(j as Map<String, dynamic>);
      expect(d.inicioEstilo.conMedallones, isTrue);
      for (final id in [...d.izquierda, ...d.derecha]) {
        final ruta = d.inicioEstilo.imagenes[id];
        expect(ruta, isNotNull, reason: 'falta el medallón de $id');
        expect(
          File('../contenido/recursos/${ruta!}').existsSync(),
          isTrue,
          reason: 'no existe $ruta',
        );
      }
    },
  );
}
