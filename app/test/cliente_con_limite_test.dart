import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ovejita_biblica/core/servidor/cliente_con_limite.dart';
import 'package:ovejita_biblica/core/servidor/red.dart';

void main() {
  final red = Red.instancia;
  late int avisos;
  setUp(() {
    avisos = 0;
    red
      ..estado = EstadoRed.buena
      ..limite = const Duration(milliseconds: 200)
      ..espera = const Duration(milliseconds: 100)
      ..alFallarConsulta = () => avisos++;
  });
  tearDown(() => red.alFallarConsulta = null);

  test('un servidor que nunca contesta no deja esperando para siempre', () {
    final cliente = ClienteConLimite(
      MockClient((_) => Completer<http.Response>().future),
    );
    final reloj = Stopwatch()..start();
    expect(
      cliente.get(Uri.parse('https://ovi.test/rpc')),
      throwsA(isA<TimeoutException>()),
    );
    return Future<void>.delayed(const Duration(milliseconds: 400), () {
      expect(reloj.elapsedMilliseconds, lessThan(1000));
      expect(avisos, 1, reason: 'la app se entera para medir la conexión');
    });
  });

  test('con respuesta a tiempo, todo igual', () async {
    final cliente = ClienteConLimite(
      MockClient((_) async => http.Response('{"ok":true}', 200)),
    );
    final r = await cliente.get(Uri.parse('https://ovi.test/rpc'));
    expect(r.body, '{"ok":true}');
    expect(avisos, 0);
  });

  test('sin buena señal espera menos', () async {
    red.estado = EstadoRed.mala;
    final cliente = ClienteConLimite(
      MockClient((_) => Completer<http.Response>().future),
    );
    final reloj = Stopwatch()..start();
    await expectLater(
      cliente.get(Uri.parse('https://ovi.test/rpc')),
      throwsA(isA<TimeoutException>()),
    );
    expect(reloj.elapsedMilliseconds, lessThan(200));
  });

  test('el límite viene del servidor, dentro de un rango sano', () {
    red.configurar({'limite_ms': 500});
    expect(red.limite, const Duration(milliseconds: 1500));
    red.configurar({'limite_ms': 3000});
    expect(red.limite, const Duration(seconds: 3));
    red.configurar({
      'lentas': {'trivia_lote': 20000},
    });
    expect(red.limiteDe('trivia_lote'), const Duration(seconds: 20));
    expect(red.limiteDe('start_play'), const Duration(seconds: 3));
  });

  test('una consulta de fondo lenta tiene su propio límite', () async {
    red.lentas = {'trivia_lote': const Duration(milliseconds: 600)};
    final cliente = ClienteConLimite(
      MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 350));
        return http.Response('[]', 200);
      }),
    );
    final r = await cliente.post(
      Uri.parse('https://ovi.test/rest/v1/rpc/trivia_lote'),
    );
    expect(r.body, '[]', reason: 'el lote puede tardar más que un botón');
    await expectLater(
      cliente.post(Uri.parse('https://ovi.test/rest/v1/rpc/start_play')),
      throwsA(isA<TimeoutException>()),
    );
  });
}
