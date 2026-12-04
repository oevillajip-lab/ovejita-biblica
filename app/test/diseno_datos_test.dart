import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/core/theme/app_style.dart';
import 'package:ovejita_biblica/core/ui/disposicion/ajustar_alto.dart';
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

  testWidgets('AjustarAlto achica lo que no entra en lugar de salirse', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 300,
            height: 200,
            child: AjustarAlto(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 12; i++)
                    const SizedBox(height: 50, child: Text('Una opción larga')),
                  const SizedBox(height: 50, child: Text('Siguiente')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final abajo = tester.getBottomLeft(find.text('Siguiente'));
    final caja = tester.getBottomLeft(find.byType(AjustarAlto));
    expect(abajo.dy, lessThanOrEqualTo(caja.dy));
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
}
