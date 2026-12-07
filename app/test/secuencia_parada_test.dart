import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/features/stop_games/secuencia_parada.dart';

/// De qué está hecha una parada lo decide el servidor. Esta prueba cuida que
/// una configuración rota no deje la parada sin nada que hacer.
void main() {
  test('lee la secuencia del modo pedido', () {
    final s = SecuenciaParada.desdeJson({
      'parada': {
        'secuencia': {
          'adultos': ['pregunta', 'pregunta', 'juego'],
          'ninos': ['juego'],
        },
      },
    }, 'adultos');
    expect(s.largo, 3);
    expect(s.actividades.last, Actividad.juego);
    expect(
      SecuenciaParada.desdeJson({
        'parada': {
          'secuencia': {
            'ninos': ['juego'],
          },
        },
      }, 'ninos').largo,
      1,
    );
  });

  test('una parada larga mezcla preguntas y juegos', () {
    final s = SecuenciaParada.desdeJson({
      'parada': {
        'secuencia': {
          'adultos': [
            'pregunta',
            'pregunta',
            'pregunta',
            'pregunta',
            'pregunta',
            'pregunta',
            'juego',
            'pregunta',
            'pregunta',
            'pregunta',
            'pregunta',
            'pregunta',
            'juego',
          ],
        },
      },
    }, 'adultos');
    expect(s.largo, 13);
    expect(s.actividades.where((a) => a == Actividad.juego).length, 2);
    expect(s.actividades.where((a) => a == Actividad.pregunta).length, 11);
  });

  test('sin configuración vale la secuencia de siempre', () {
    expect(
      SecuenciaParada.desdeJson(null, 'adultos').largo,
      SecuenciaParada.basica.largo,
    );
    expect(
      SecuenciaParada.desdeJson(const {}, 'adultos').largo,
      SecuenciaParada.basica.largo,
    );
  });

  test('una lista vacía no deja la parada sin nada que hacer', () {
    final s = SecuenciaParada.desdeJson({
      'parada': {
        'secuencia': {'adultos': <String>[]},
      },
    }, 'adultos');
    expect(s.largo, SecuenciaParada.basica.largo);
  });

  test('se descartan las actividades que no existen', () {
    final s = SecuenciaParada.desdeJson({
      'parada': {
        'secuencia': {
          'adultos': ['pregunta', 'cualquier_cosa', 7, null, 'juego'],
        },
      },
    }, 'adultos');
    expect(s.actividades, [Actividad.pregunta, Actividad.juego]);
  });

  test('una configuración con mala forma no rompe nada', () {
    expect(
      SecuenciaParada.desdeJson('basura', 'adultos').largo,
      SecuenciaParada.basica.largo,
    );
    expect(
      SecuenciaParada.desdeJson({'parada': 'basura'}, 'adultos').largo,
      SecuenciaParada.basica.largo,
    );
  });
}
