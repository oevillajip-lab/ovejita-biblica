import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/resources/recursos.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'descarga, verifica la firma, limpia lo viejo y sigue los grupos',
    () async {
      SharedPreferences.setMockInitialValues({});
      final archivos = {
        '/a.json': '{"hola": 1}'.codeUnits,
        '/b.png': List<int>.generate(50, (i) => i),
        '/zona.png': List<int>.generate(30, (i) => 255 - i),
      };
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) {
        final datos = archivos[req.uri.path];
        if (datos == null) {
          req.response.statusCode = 404;
        } else {
          req.response.add(datos);
        }
        req.response.close();
      });
      final base = 'http://127.0.0.1:${server.port}';
      String firma(List<int> d) => sha1.convert(d).toString();

      final dir = await Directory.systemTemp.createTemp('recursos');
      // Restos de una versión anterior: se tienen que borrar.
      File('${dir.path}/viejo.png').writeAsStringSync('x');
      File('${dir.path}/algo.png.parte').writeAsStringSync('x');

      final lista = [
        Recurso(
          clave: 'assets/a.json',
          url: '$base/a.json',
          hash: firma(archivos['/a.json']!),
          bytes: 11,
          grupo: 'base',
          orden: 0,
        ),
        Recurso(
          clave: 'assets/b.png',
          url: '$base/b.png',
          hash: firma(archivos['/b.png']!),
          bytes: 50,
          grupo: 'base',
          orden: 10,
        ),
        // Firma equivocada: no se acepta.
        Recurso(
          clave: 'assets/malo.png',
          url: '$base/b.png',
          hash: 'abc',
          bytes: 50,
          grupo: 'base',
          orden: 20,
        ),
        Recurso(
          clave: 'assets/zona.png',
          url: '$base/zona.png',
          hash: firma(archivos['/zona.png']!),
          bytes: 30,
          grupo: 'zona-2',
          orden: 20,
        ),
      ];
      // Las pruebas de Flutter bloquean internet; este servidor es local.
      final r = HttpOverrides.runWithHttpOverrides(
        () => Recursos.prueba(traer: () async => lista, dir: dir),
        _HttpReal(),
      );
      await r.iniciar();
      Future<void> esperar(bool Function() listo) async {
        for (var i = 0; i < 100 && !listo(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      }

      await esperar(() => r.progreso.value.listos >= 61);
      expect(await r.texto('assets/a.json'), '{"hola": 1}');
      expect(File('${dir.path}/viejo.png').existsSync(), isFalse);
      expect(File('${dir.path}/algo.png.parte').existsSync(), isFalse);
      expect(await r.obtener('assets/malo.png'), isNull);
      // La zona 2 no se baja hasta desbloquearla.
      expect(File('${dir.path}/${lista[3].nombreLocal}').existsSync(), isFalse);
      r.desbloquear(['zona-2']);
      await esperar(
        () => File('${dir.path}/${lista[3].nombreLocal}').existsSync(),
      );
      expect(File('${dir.path}/${lista[3].nombreLocal}').existsSync(), isTrue);

      await server.close(force: true);
      await dir.delete(recursive: true);
    },
  );

  test('un juego ya bajado se arma aunque falte bajar algo nuevo', () async {
    SharedPreferences.setMockInitialValues({});
    final pagina = '<html>juego</html>'.codeUnits;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) {
      // Solo la página: el dibujo nuevo «no se puede bajar» (sin conexión).
      if (req.uri.path == '/index.html') {
        req.response.add(pagina);
      } else {
        req.response.statusCode = 404;
      }
      req.response.close();
    });
    final base = 'http://127.0.0.1:${server.port}';
    final dir = await Directory.systemTemp.createTemp('recursos');
    final grupo = 'juego-prueba-${DateTime.now().microsecondsSinceEpoch}';
    final lista = [
      Recurso(
        clave: 'assets/juegos_web/prueba/index.html',
        url: '$base/index.html',
        hash: sha1.convert(pagina).toString(),
        bytes: pagina.length,
        grupo: grupo,
        orden: 0,
      ),
      Recurso(
        clave: 'assets/iconos/nuevo.png',
        url: '$base/nuevo.png',
        hash: 'nueva-version',
        bytes: 10,
        grupo: 'otro',
        orden: 0,
      ),
      Recurso(
        clave: 'assets/juegos_web/nunca/index.html',
        url: '$base/nunca.html',
        hash: 'no-esta',
        bytes: 10,
        grupo: '$grupo-nunca',
        orden: 0,
      ),
    ];
    final r = HttpOverrides.runWithHttpOverrides(
      () => Recursos.prueba(traer: () async => lista, dir: dir),
      _HttpReal(),
    );
    await r.iniciar();
    final carpeta = await HttpOverrides.runWithHttpOverrides(
      () => r.armarCarpeta(
        grupo,
        base: 'assets/juegos_web/prueba/',
        extras: ['assets/iconos/nuevo.png'],
      ),
      _HttpReal(),
    );
    expect(carpeta, isNotNull);
    expect(
      File('$carpeta/index.html').readAsStringSync(),
      '<html>juego</html>',
    );
    // Sin la página del juego, no hay juego.
    final nunca = await HttpOverrides.runWithHttpOverrides(
      () => r.armarCarpeta('$grupo-nunca', base: 'assets/juegos_web/nunca/'),
      _HttpReal(),
    );
    expect(nunca, isNull);
    await Directory(carpeta!).delete(recursive: true);
    await server.close(force: true);
    await dir.delete(recursive: true);
  });

  test(
    'sin poder bajar la versión nueva, se usa la anterior al instante',
    () async {
      SharedPreferences.setMockInitialValues({});
      final viejo = 'mapa viejo'.codeUnits;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) {
        // La versión nueva no se puede bajar (sin conexión o señal mala).
        if (req.uri.path == '/v1.json') {
          req.response.add(viejo);
        } else {
          req.response.statusCode = 404;
        }
        req.response.close();
      });
      final base = 'http://127.0.0.1:${server.port}';
      final dir = await Directory.systemTemp.createTemp('recursos');
      Recurso version(String url, String hash) => Recurso(
        clave: 'assets/mapa.json',
        url: '$base/$url',
        hash: hash,
        bytes: 10,
        grupo: 'base',
        orden: 0,
      );
      var lista = [version('v1.json', sha1.convert(viejo).toString())];
      final r = HttpOverrides.runWithHttpOverrides(
        () => Recursos.prueba(traer: () async => lista, dir: dir),
        _HttpReal(),
      );
      await HttpOverrides.runWithHttpOverrides(r.iniciar, _HttpReal());
      expect(
        await HttpOverrides.runWithHttpOverrides(
          () => r.texto('assets/mapa.json'),
          _HttpReal(),
        ),
        'mapa viejo',
      );
      // El servidor publica otra versión: la anterior no se borra.
      lista = [version('v2.json', 'otra-version')];
      await HttpOverrides.runWithHttpOverrides(r.actualizar, _HttpReal());
      final reloj = Stopwatch()..start();
      expect(
        await HttpOverrides.runWithHttpOverrides(
          () => r.texto('assets/mapa.json'),
          _HttpReal(),
        ),
        'mapa viejo',
      );
      expect(reloj.elapsed, lessThan(const Duration(seconds: 1)));
      await server.close(force: true);
      await dir.delete(recursive: true);
    },
  );

  test('una dirección de internet se carga de la red, no del teléfono', () {
    // Los accesorios se publican como direcciones enteras
    // (accesorios/<lugar>/<id>.png?v=...) y NO están en la lista de recursos
    // ni adentro del APK. Antes se las buscaba entre los archivos del
    // teléfono: no aparecían nunca, el dibujo quedaba vacío y el accesorio se
    // volvía invisible sin ningún aviso (gafas de sol, túnica blanca y
    // bufanda mostaza, 22/12).
    const url =
        'https://pub-3199a90d279e4e33b0831beb1e2cdccc.r2.dev'
        '/accesorios/ojos/gafas-sol.png?v=78bdee2d';
    final p = Recursos.instance.imagen(url);
    expect(
      p,
      isA<CachedNetworkImageProvider>(),
      reason: 'una dirección http tiene que ir a la red',
    );
    expect((p as CachedNetworkImageProvider).url, url);

    // Una ruta normal sigue saliendo de donde salía siempre.
    expect(
      Recursos.instance.imagen('assets/juegos/objetos/lampara.png'),
      isNot(isA<CachedNetworkImageProvider>()),
    );
  });
}

/// Cliente HTTP de verdad (sin el bloqueo de las pruebas).
class _HttpReal extends HttpOverrides {}
