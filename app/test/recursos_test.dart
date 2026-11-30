import 'dart:io';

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
}

/// Cliente HTTP de verdad (sin el bloqueo de las pruebas).
class _HttpReal extends HttpOverrides {}
