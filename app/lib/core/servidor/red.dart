import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../errores/errores.dart';

/// Cómo está la señal para hablar con el servidor.
enum EstadoRed {
  /// El servidor contesta rápido: todo normal.
  buena,

  /// Hay red, pero el servidor no contesta a tiempo: se juega sin conexión
  /// sin avisar y se vuelve a probar cada [Red.reintento].
  mala,

  /// Sin red (modo avión, datos apagados, sin wifi): se juega sin conexión
  /// sin consultar nada.
  sin,
}

/// Mide la señal sin hacer esperar al jugador: sin red se sabe al instante,
/// y con red mala se espera como mucho [espera]. Los tiempos vienen del
/// servidor (app_config 'conexion': espera_ms, reintento_min); hasta tenerlos
/// valen los de fábrica o los de la última vez.
class Red {
  Red._();

  static final instancia = Red._();

  /// Cuánto se espera al servidor antes de seguir sin conexión.
  Duration espera = const Duration(seconds: 8);

  /// Con señal mala, cada cuánto se vuelve a probar (en segundo plano).
  Duration reintento = const Duration(minutes: 5);

  /// Sin red, cada cuánto se mira si volvió (no sale del teléfono).
  static const mirarSiVolvio = Duration(seconds: 30);

  /// Lo último que se midió.
  EstadoRed estado = EstadoRed.buena;

  /// Lo máximo que espera cualquier consulta al servidor (de cualquier
  /// pantalla o botón) antes de darse por fallida: nada queda cargando para
  /// siempre si se corta la señal. Ver [ClienteConLimite].
  Duration limite = const Duration(seconds: 6);

  /// Consultas que corren por detrás y pueden tardar más sin hacer esperar
  /// a nadie (por ejemplo, la descarga del lote de preguntas): nombre de la
  /// función → su límite. Del servidor (conexion.lentas).
  Map<String, Duration> lentas = const {
    'trivia_lote': Duration(seconds: 20),
    'sync_offline': Duration(seconds: 15),
    'delete-account': Duration(seconds: 20),
  };

  /// Renovar la sesión (auth) puede tardar más en el teléfono: cortarla a
  /// los pocos segundos dejaba a la app «sin conexión» con internet.
  static const _sesion = Duration(seconds: 15);

  /// El límite de una consulta a la función [nombre] (o de cualquier otra;
  /// 'auth' es la sesión).
  Duration limiteDe(String? nombre) =>
      lentas[nombre] ?? (nombre == 'auth' ? _sesion : limite);

  /// Lo avisa [ClienteConLimite] cuando una consulta no llegó (sin señal o
  /// señal mala): la app mide la conexión y, si hace falta, sigue sin ella.
  void Function()? alFallarConsulta;

  /// Toma los tiempos del servidor.
  void configurar(Map<String, dynamic> conexion) {
    final ms = conexion['espera_ms'];
    if (ms is num) {
      espera = Duration(milliseconds: ms.toInt().clamp(1000, 15000));
    }
    final min = conexion['reintento_min'];
    if (min is num) {
      reintento = Duration(seconds: (min * 60).round().clamp(30, 3600));
    }
    final tope = conexion['limite_ms'];
    if (tope is num) {
      limite = Duration(milliseconds: tope.toInt().clamp(1500, 15000));
    }
    final l = conexion['lentas'];
    if (l is Map) {
      lentas = {
        for (final e in l.entries)
          if (e.value is num)
            '${e.key}': Duration(
              milliseconds: (e.value as num).toInt().clamp(1500, 60000),
            ),
      };
    }
  }

  /// ¿El teléfono tiene alguna red? Sin red (modo avión, datos apagados)
  /// falla al instante, sin salir a internet.
  static Future<bool> hayRed() async {
    try {
      final host = Uri.parse(Env.supabaseUrl).host;
      final r = await InternetAddress.lookup(host)
          .timeout(const Duration(milliseconds: 1500));
      return r.isNotEmpty && r.first.rawAddress.isNotEmpty;
    } on SocketException {
      return false; // Sin red: es lo que se quería saber.
    } on TimeoutException {
      return false; // Ni el nombre del servidor se resuelve: como sin red.
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'red.hay_red');
      return false;
    }
  }

  /// Mide la señal: siempre se prueba de verdad con una consulta mínima al
  /// servidor (espera como mucho [espera]). Sin red esa consulta falla al
  /// instante, así que no se hace esperar a nadie. Que el teléfono tarde en
  /// encontrar la dirección del servidor no alcanza para decir «sin red»:
  /// pasaba con internet funcionando y la app se ponía sin conexión sola.
  Future<EstadoRed> medir(SupabaseClient client) async {
    final red = hayRed();
    try {
      await client.rpc<dynamic>('get_app_release').timeout(espera);
      return estado = EstadoRed.buena;
    } on TimeoutException {
      return estado = sinRespuesta(hayRed: await red);
    } catch (fallo, pila) {
      // Contestó con un error o se cortó: para el jugador, sin conexión.
      Errores.anotar(fallo, pila, 'red.medir');
      return estado = sinRespuesta(hayRed: await red);
    }
  }

  /// El servidor no contestó: con red es señal mala (se reintenta cada
  /// [reintento]); sin red, se mira seguido si volvió ([mirarSiVolvio]).
  static EstadoRed sinRespuesta({required bool hayRed}) =>
      hayRed ? EstadoRed.mala : EstadoRed.sin;
}
