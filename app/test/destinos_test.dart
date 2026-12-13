import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/destinos/destinos.dart';
import 'package:ovejita_biblica/core/novedades/novedades.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('un destino se parte en su tipo y sus ids', () {
    final logro = Destinos.partir('logro:a,b');
    expect(logro.$1, 'logro');
    expect(logro.$2, ['a', 'b']);
    final ropa = Destinos.partir('accesorio:bufanda_roja');
    expect(ropa.$1, 'accesorio');
    expect(ropa.$2, ['bufanda_roja']);
    final solo = Destinos.partir('retos');
    expect(solo.$1, 'retos');
    expect(solo.$2, isEmpty);
    expect(Destinos.partir('logro: a , ,b').$2, ['a', 'b']);
  });

  test('lo ganado es nuevo hasta que se ve', () async {
    SharedPreferences.setMockInitialValues({});
    final n = Novedades.instancia;
    await n.cargar();
    n.agregar('accesorio', ['gorro']);
    expect(n.esNuevo('accesorio', 'gorro'), isTrue);
    expect(n.cantidad('accesorio'), 1);
    n.visto('accesorio', 'gorro');
    expect(n.esNuevo('accesorio', 'gorro'), isFalse);
    expect(n.cantidad('accesorio'), 0);
  });
}
