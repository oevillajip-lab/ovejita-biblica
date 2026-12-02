import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/features/bible/bible_repository.dart';
import 'package:ovejita_biblica/features/bible/buscador/buscador_biblia.dart';

void main() {
  test('sin tildes ni mayúsculas', () {
    expect(BuscadorBiblia.normal('Corazón'), 'corazon');
    expect(BuscadorBiblia.normal('ÁNGEL Ñandú'), 'angel nandu');
  });

  test('similares: plurales y formas de la misma raíz', () {
    expect(BuscadorBiblia.raiz('amores'), BuscadorBiblia.raiz('amor'));
    expect(BuscadorBiblia.raiz('amoroso'), BuscadorBiblia.raiz('amor'));
    expect(BuscadorBiblia.raiz('aman'), BuscadorBiblia.raiz('amar'));
  });

  test('con menos de 3 letras no busca', () async {
    final b = await BuscadorBiblia.buscar(BibleRepository(), 'y');
    expect(b.encontrados, isEmpty);
    expect(b.aviso, contains('3 letras'));
  });
}
