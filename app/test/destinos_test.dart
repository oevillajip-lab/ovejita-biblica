import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/destinos/destinos.dart';
import 'package:ovejita_biblica/core/novedades/novedades.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('un destino se parte en su tipo y sus ids', () {
    expect(Destinos.partir('logro:a,b'), ('logro', ['a', 'b']));
    expect(Destinos.partir('accesorio:bufanda_roja'), (
      'accesorio',
      ['bufanda_roja'],
    ));
    expect(Destinos.partir('retos'), ('retos', <String>[]));
    expect(Destinos.partir('logro: a , ,b'), ('logro', ['a', 'b']));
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
