import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/offline/cifra.dart';
import 'package:ovejita_biblica/core/offline/preguntas_guardadas.dart';
import 'package:ovejita_biblica/games/trivia/trivia_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

PreguntaGuardada _p(int id, {String cat = 'personajes', String? libro}) =>
    PreguntaGuardada(
      id: id,
      pregunta: 'Pregunta $id',
      opciones: const ['A', 'B', 'C', 'D'],
      correcta: id % 4,
      categoria: cat,
      libro: libro,
    );

void main() {
  late Directory dir;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('preguntas');
    PreguntasGuardadas.carpetaPrueba = dir;
    PreguntasGuardadas.instancia
      ..repaso = true
      ..repasoPremios = false;
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('lo cifrado no se lee a simple vista y vuelve igual', () {
    const texto = '[{"p":"¿Quién construyó el arca?","c":0}]';
    final cifrado = Cifra.cifrar(texto);
    expect(String.fromCharCodes(cifrado).contains('arca'), isFalse);
    expect(Cifra.descifrar(cifrado), texto);
    expect(() => Cifra.descifrar([1, 2, 3]), throwsFormatException);
  });

  test('el lote se guarda cifrado y lo jugado pasa a repaso', () async {
    final g = PreguntasGuardadas.instancia;
    await g.usarLote([
      _p(1, libro: 'GEN'),
      _p(2, libro: 'EXO'),
      _p(4, cat: 'milagros'),
    ]);
    final archivo = File('${dir.path}/preguntas.bin');
    expect(archivo.existsSync(), isTrue);
    expect(
      String.fromCharCodes(archivo.readAsBytesSync()).contains('Pregunta'),
      isFalse,
    );

    expect(g.cantidad, 3);
    expect(
      g.ronda(2, libros: ['EXO']).first.id,
      2,
      reason: 'primero el libro pedido',
    );
    expect(g.deCategoria('milagros')!.id, 4);

    await g.usar(2);
    expect(g.esRepaso(2), isTrue, reason: 'ya jugada: queda para repasar');
    expect(g.ronda(10).map((p) => p.id), isNot(contains(2)));
    expect(g.ronda(10, repaso: true).map((p) => p.id), [2]);
  });

  test('avisa una vez al 80 % y otra al terminar; después, repaso', () async {
    final g = PreguntasGuardadas.instancia;
    await g.usarLote([for (var i = 1; i <= 5; i++) _p(i)]);
    for (var i = 1; i <= 3; i++) {
      await g.usar(i);
      expect(g.avisoParaDar(), isNull, reason: 'todavía quedan bastantes');
    }
    await g.usar(4);
    expect(g.avisoParaDar(), textoQuedanPocas());
    expect(g.avisoParaDar(), isNull, reason: 'no se repite');
    expect(g.enRepaso, isFalse);
    await g.usar(5);
    expect(g.enRepaso, isTrue);
    expect(g.hayRepaso, isTrue);
    expect(g.avisoParaDar(), textoSinPreguntasNuevas());
    expect(g.avisoParaDar(), isNull);
    expect(g.deCategoria('personajes'), isNull);
    expect(g.deCategoria('personajes', repaso: true), isNotNull);
  });

  test('al reponer no repite ni las que quedan ni las ya jugadas', () async {
    final g = PreguntasGuardadas.instancia;
    await g.usarLote([for (var i = 1; i <= 4; i++) _p(i)]);
    await g.usar(1);
    await g.usar(2);
    await g.reponer([_p(1), _p(2), _p(3), _p(5), _p(6)]);
    final ids = g.ronda(10).map((p) => p.id).toList()..sort();
    expect(ids, [3, 4, 5, 6], reason: 'la 1 y la 2 ya se jugaron');
    expect(g.esRepaso(1), isTrue, reason: 'siguen para repasar');
    expect(g.jugado, 0, reason: 'se repuso: vuelve a contar desde cero');
  });

  test('en una parada no sale la pregunta que regala el libro', () async {
    final g = PreguntasGuardadas.instancia;
    await g.usarLote([
      const PreguntaGuardada(
        id: 1,
        pregunta: '¿De qué libro de la Biblia es esto? «En el principio…»',
        opciones: ['Génesis', 'Éxodo'],
        correcta: 0,
        referencia: 'Génesis 1',
        libro: 'GEN',
      ),
      const PreguntaGuardada(
        id: 2,
        pregunta: '¿Quién construyó el arca?',
        opciones: ['Noé', 'Moisés'],
        correcta: 0,
        referencia: 'Génesis 6',
        libro: 'GEN',
      ),
    ]);
    final enMundo = g.ronda(5, libros: ['GEN']).map((p) => p.id).toList();
    expect(enMundo, [2], reason: 'la que regala el libro no va en el mundo');
    final enRuleta = g.ronda(5).map((p) => p.id).toList()..sort();
    expect(enRuleta, [1, 2], reason: 'en la ruleta sí vale');
  });

  test('si el servidor manda las que regalan el libro, se descartan', () {
    const regala = PreguntaGuardada(
      id: 1,
      pregunta: '¿De qué libro es esto?',
      opciones: ['Génesis', 'Éxodo'],
      correcta: 0,
      referencia: 'Génesis 1',
      libro: 'GEN',
    );
    const otra = PreguntaGuardada(
      id: 2,
      pregunta: '¿Quién construyó el arca?',
      opciones: ['Noé', 'Moisés'],
      correcta: 0,
      referencia: 'Génesis 6',
      libro: 'GEN',
    );
    const deOtroMundo = PreguntaGuardada(
      id: 3,
      pregunta: '¿De qué libro es esto?',
      opciones: ['Éxodo', 'Levítico'],
      correcta: 0,
      referencia: 'Éxodo 3',
      libro: 'EXO',
    );
    const todas = [regala, otra, deOtroMundo];
    expect(PreguntasGuardadas.sinRegalos(todas, ['GEN']).map((p) => p.id), [
      2,
      3,
    ]);
    expect(PreguntasGuardadas.sinRegalos(todas, null).length, 3);
  });

  test('una pregunta de internet con el libro de su cita entre las opciones '
      'se descarta', () {
    expect(citaRegalaElLibro('Génesis 3', ['Génesis', 'Éxodo']), isTrue);
    expect(citaRegalaElLibro('1 Juan 3', ['Juan', 'Éxodo']), isFalse);
    expect(citaRegalaElLibro('Génesis 6', ['Noé', 'Moisés']), isFalse);
    expect(citaRegalaElLibro(null, ['Génesis']), isFalse);
  });

  test('el servidor decide el repaso: apagado pide internet', () async {
    final g = PreguntasGuardadas.instancia;
    await g.usarLote([_p(1)]);
    await g.usar(1);
    expect(g.repasoSinPremios, isTrue);
    g.repaso = false;
    expect(g.sinNada, isTrue);
    expect(g.repasoSinPremios, isFalse);
    expect(g.ronda(5, repaso: true), isEmpty);
    expect(g.deCategoria('personajes', repaso: true), isNull);
  });

  test('con premios en el repaso, lo repasado se anota', () async {
    await PreguntasGuardadas.instancia.usarLote([_p(7)]);
    await PreguntasGuardadas.instancia.usar(7);
    PreguntasGuardadas.instancia.repasoPremios = true;
    expect(PreguntasGuardadas.instancia.repasoSinPremios, isFalse);
    final anotadas = <(int, int)>[];
    final repo = TriviaRepository(
      SupabaseClient('http://127.0.0.1:9', 'clave'),
      alAnotar: (q, o) => anotadas.add((q, o)),
      sinConexion: () => true,
    );
    final ronda = await repo.preguntasDelTelefono(1);
    expect(ronda.single.id, 7);
    final a = await repo.answer(7, 3);
    expect(a.repaso, isFalse, reason: 'paga: no lleva el cartel de repaso');
    expect(anotadas, [(7, 3)]);
  });

  test(
    'sin internet la trivia sigue con el teléfono y anota la respuesta',
    () async {
      await PreguntasGuardadas.instancia.usarLote([_p(5), _p(6)]);
      // Un servidor que no existe: falla enseguida, como sin conexión.
      final client = SupabaseClient('http://127.0.0.1:9', 'clave');
      final anotadas = <(int, int)>[];
      final repo = TriviaRepository(
        client,
        alAnotar: (q, o) => anotadas.add((q, o)),
      );

      final ronda = await repo.fetchRound(size: 2);
      expect(ronda.map((q) => q.id).toSet(), {5, 6});
      final a = await repo.answer(5, 1);
      expect(a.correct, isTrue);
      expect(a.sinConexion, isTrue);
      expect(
        a.stepsAwarded,
        0,
        reason: 'los premios los da el servidor después',
      );
      expect(anotadas, [(5, 1)]);
      expect(
        PreguntasGuardadas.instancia.esRepaso(5),
        isTrue,
        reason: 'ya jugada',
      );

      // Una pregunta del servidor que no está guardada: avisa para seguir.
      await expectLater(repo.answer(999, 0), throwsA(isA<SinConexionTrivia>()));
    },
  );
}
