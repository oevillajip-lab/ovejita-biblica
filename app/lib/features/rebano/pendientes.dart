import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/errores/errores.dart';
import '../../core/ui/globo_aviso.dart';

/// Lo pendiente del jugador (servidor: pendientes): mensajes sin leer del
/// rebaño y de amigos, y lo que queda por hacer, para marcarlo hasta que se
/// haga (no se apaga solo al entrar).
class SinLeer {
  const SinLeer({
    this.rebano = 0,
    this.amigos = 0,
    this.amistad = 0,
    this.desafios = 0,
    this.invitacionesRebano = 0,
    this.retoDia = false,
    this.reto = false,
    this.examen = false,
    this.competencia = false,
    this.solicitudes = 0,
  });

  /// Mensajes sin leer del rebaño.
  final int rebano;

  /// Mensajes sin leer de amigos.
  final int amigos;
  final int amistad;
  final int desafios;
  final int invitacionesRebano;
  final bool retoDia;
  final bool reto;
  final bool examen;
  final bool competencia;

  /// Pedidos de entrada (solo los ve el pastor).
  final int solicitudes;

  /// Hay algo por hacer en el rebaño (además de los mensajes).
  bool get tareasRebano =>
      retoDia || reto || examen || competencia || solicitudes > 0;

  /// La marca del botón del rebaño: mensajes, pedidos o invitaciones con
  /// número; si solo hay tareas, «!».
  int get globoRebano {
    final n = rebano + solicitudes + invitacionesRebano;
    if (n > 0) return n;
    return tareasRebano ? GloboAviso.alerta : 0;
  }

  /// La marca de Amigos: mensajes y solicitudes de amistad.
  int get globoAmigos => amigos + amistad;

  /// Pide al servidor lo pendiente (sin conexión: nada).
  static Future<SinLeer> pedir(BuildContext context) async {
    final app = AppScope.of(context);
    if (app.offline || app.auth.currentUser == null) return const SinLeer();
    try {
      final r = await app.client.rpc<dynamic>('pendientes');
      if (r is! Map) return const SinLeer();
      final reb = r['rebano'] is Map
          ? Map<String, dynamic>.from(r['rebano'] as Map)
          : const <String, dynamic>{};
      int n(Object? v) => (v as num?)?.toInt() ?? 0;
      return SinLeer(
        rebano: n(reb['mensajes']),
        amigos: n(r['amigos_mensajes']),
        amistad: n(r['amistad']),
        desafios: n(r['desafios']),
        invitacionesRebano: n(r['invitaciones_rebano']),
        retoDia: reb['reto_dia'] == true,
        reto: reb['reto'] == true,
        examen: reb['examen'] == true,
        competencia: reb['competencia'] == true,
        solicitudes: n(reb['solicitudes']),
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'mensajes.pedir');
      return const SinLeer();
    }
  }
}
