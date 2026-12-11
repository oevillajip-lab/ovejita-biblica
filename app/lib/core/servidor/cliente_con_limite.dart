import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'red.dart';

/// El cliente HTTP de todas las consultas al servidor (Supabase): ninguna
/// espera más de [Red.limite] (6 s de fábrica; con señal mala, [Red.espera]).
/// Las de fondo que pueden tardar más van en [Red.lentas]. Si se corta la señal en medio del juego, la
/// consulta falla a tiempo (quien la hizo ya maneja el error) en vez de
/// dejar una pantalla o un botón pensando para siempre, y se avisa a la app
/// para que mida la conexión y siga sin ella si hace falta.
class ClienteConLimite extends http.BaseClient {
  ClienteConLimite([http.Client? interno])
    : _interno = interno ?? http.Client();

  final http.Client _interno;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    // Ya sin buena señal, lo que se intente espera poco (lo de la medición
    // de fondo también).
    final red = Red.instancia;
    final partes = request.url.pathSegments;
    // Nombre de la función (rpc/<nombre> o functions/v1/<nombre>).
    final funcion = partes.isNotEmpty && partes.first == 'auth'
        ? 'auth'
        : partes.length > 1 &&
              (partes[partes.length - 2] == 'rpc' ||
                  partes.contains('functions'))
        ? partes.last
        : null;
    // La sesión siempre con su margen; lo demás, con señal dudosa, espera
    // lo que espera la medición.
    final limite = red.estado == EstadoRed.buena || funcion == 'auth'
        ? red.limiteDe(funcion)
        : red.espera;
    final http.StreamedResponse r;
    try {
      r = await _interno.send(request).timeout(limite);
    } on TimeoutException {
      _avisar();
      rethrow;
    } on SocketException {
      _avisar();
      rethrow;
    } on http.ClientException {
      _avisar();
      rethrow;
    }
    // El cuerpo también: si deja de llegar por [limite], se corta.
    final cuerpo = r.stream.timeout(
      limite,
      onTimeout: (sink) {
        _avisar();
        sink
          ..addError(TimeoutException('Respuesta cortada', limite))
          ..close();
      },
    );
    return http.StreamedResponse(
      cuerpo,
      r.statusCode,
      contentLength: r.contentLength,
      request: r.request,
      headers: r.headers,
      isRedirect: r.isRedirect,
      persistentConnection: r.persistentConnection,
      reasonPhrase: r.reasonPhrase,
    );
  }

  void _avisar() => Red.instancia.alFallarConsulta?.call();

  @override
  void close() => _interno.close();
}
