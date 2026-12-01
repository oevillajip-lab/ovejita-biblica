import 'package:flutter_test/flutter_test.dart';

import 'package:ovejita_biblica/core/sound/lista_sonidos.dart';

void main() {
  test('el servidor manda, y lo que no conoce sale del juego', () {
    final juego = {
      'eventos': {
        'ganar': {'archivo': 'ganar-arpa.ogg', 'volumen': 0.9},
        'pasos': {'archivo': 'pasos.ogg', 'volumen': 0.45},
      },
      'musica': {
        'volumen': 0.45,
        'listas': {
          'fondo_ninos': ['fondo-ninos.ogg'],
          'concentracion': ['fondo-adultos-1.ogg'],
        },
      },
    };
    final servidor = {
      'eventos': {
        'ganar': {'archivo': 'ganar.ogg', 'volumen': 0.9},
      },
      'musica': {
        'volumen': 0.5,
        'listas': {
          'fondo_ninos': ['otra.ogg', 'mas.ogg'],
        },
      },
    };

    final r = combinarListas(juego, servidor);
    final eventos = r['eventos'] as Map<String, dynamic>;
    final musica = r['musica'] as Map<String, dynamic>;
    final listas = musica['listas'] as Map<String, dynamic>;

    // Lo del servidor reemplaza.
    expect((eventos['ganar'] as Map)['archivo'], 'ganar.ogg');
    expect(musica['volumen'], 0.5);
    expect(listas['fondo_ninos'], ['otra.ogg', 'mas.ogg']);
    // Lo que el servidor todavía no tiene sigue sonando.
    expect((eventos['pasos'] as Map)['archivo'], 'pasos.ogg');
    expect(listas['concentracion'], ['fondo-adultos-1.ogg']);
  });
}
