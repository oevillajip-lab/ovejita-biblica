import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/features/bible/estudio/buscar_estudio.dart';

void main() {
  List<String> marca({String texto = '', String nota = ''}) =>
      BuscarEstudio.palabrasDe(
        libro: 'Deuteronomio',
        capitulo: 5,
        versiculo: 10,
        texto: texto,
        nota: nota,
      );

  const texto =
      'y que hago misericordia a millares, a los que me aman y guardan mis '
      'mandamientos.';

  test('busca en el texto del versículo (antes solo libro y nota)', () {
    final resaltar = <String>{};
    expect(
      BuscarEstudio.coincide(
        BuscarEstudio.consulta('mandamiento'),
        marca(texto: texto),
        resaltar: resaltar,
      ),
      isTrue,
    );
    expect(resaltar, contains('mandamientos'));
  });

  test('sin tildes, a medio escribir y con varias palabras', () {
    expect(
      BuscarEstudio.coincide(
        BuscarEstudio.consulta('MISERICÓRDIA'),
        marca(texto: texto),
      ),
      isTrue,
    );
    expect(
      BuscarEstudio.coincide(
        BuscarEstudio.consulta('mandam'),
        marca(texto: texto),
      ),
      isTrue,
    );
    expect(
      BuscarEstudio.coincide(
        BuscarEstudio.consulta('aman guardan'),
        marca(texto: texto),
      ),
      isTrue,
    );
    expect(
      BuscarEstudio.coincide(
        BuscarEstudio.consulta('aman pecado'),
        marca(texto: texto),
      ),
      isFalse,
    );
  });

  test('citas, número de versículo y nota', () {
    expect(
      BuscarEstudio.coincide(
        BuscarEstudio.consulta('Deuteronomio 5:10'),
        marca(),
      ),
      isTrue,
    );
    expect(
      BuscarEstudio.coincide(BuscarEstudio.consulta('10'), marca()),
      isTrue,
    );
    expect(
      BuscarEstudio.coincide(BuscarEstudio.consulta('7'), marca()),
      isFalse,
    );
    expect(
      BuscarEstudio.coincide(
        BuscarEstudio.consulta('estudiar'),
        marca(nota: 'para estudiar el domingo'),
      ),
      isTrue,
    );
  });

  test('sinónimos', () {
    expect(
      BuscarEstudio.coincide(
        BuscarEstudio.consulta('preceptos'),
        marca(texto: texto),
        sinonimos: const {
          'preceptos': ['mandamientos'],
        },
      ),
      isTrue,
    );
  });
}
