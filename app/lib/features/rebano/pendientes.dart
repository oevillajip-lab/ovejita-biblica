import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/app_state.dart';
import '../../core/errores/errores.dart';
import '../../core/ui/globo_aviso.dart';
import '../desafio/desafio_repository.dart';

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

  /// Una copia con cambios (lo que la app ya sabe que se hizo).
  SinLeer copiar({
    int? rebano,
    int? amigos,
    int? amistad,
    int? desafios,
    int? invitacionesRebano,
    bool? retoDia,
    bool? reto,
    bool? examen,
    bool? competencia,
    int? solicitudes,
  }) => SinLeer(
    rebano: rebano ?? this.rebano,
    amigos: amigos ?? this.amigos,
    amistad: amistad ?? this.amistad,
    desafios: desafios ?? this.desafios,
    invitacionesRebano: invitacionesRebano ?? this.invitacionesRebano,
    retoDia: retoDia ?? this.retoDia,
    reto: reto ?? this.reto,
    examen: examen ?? this.examen,
    competencia: competencia ?? this.competencia,
    solicitudes: solicitudes ?? this.solicitudes,
  );

  /// Lo pendiente que se ve en toda la app (Pendientes.instancia).
  static SinLeer get actual => Pendientes.instancia.sinLeer;

  /// Pide al servidor lo pendiente y lo deja en [Pendientes] (sin conexión:
  /// lo que ya se sabía).
  static Future<SinLeer> pedir(BuildContext context) async {
    await Pendientes.instancia.refrescar(AppScope.of(context));
    return Pendientes.instancia.sinLeer;
  }
}

/// Lo pendiente de toda la app (mensajes, avisos, tareas del rebaño,
/// desafíos), en un solo lugar: todas las pantallas lo miran, así un cambio
/// se ve en todos lados al instante. Al tocar algo (leer, hacer una tarea)
/// la pantalla lo marca acá en el momento y el servidor se entera por
/// detrás; [refrescar] trae lo que cambió afuera (un mensaje nuevo).
class Pendientes extends ChangeNotifier {
  Pendientes._() {
    // Un desafío cambió: el numerito de Desafíos se pone al día solo.
    DesafioRepository.cambios.addListener(() {
      final app = _app;
      if (app != null) unawaited(refrescar(app));
    });
  }

  /// La app de la última consulta (para ponerse al día sola).
  AppState? _app;

  static final instancia = Pendientes._();

  SinLeer _sinLeer = const SinLeer();
  int _avisos = 0;

  /// Versión de lo marcado acá: una respuesta del servidor que salió antes
  /// de marcar algo no lo deshace.
  int _marca = 0;

  SinLeer get sinLeer => _sinLeer;

  /// Avisos sin leer (la campanita).
  int get avisos => _avisos;

  /// Trae lo pendiente del servidor (con conexión).
  Future<void> refrescar(AppState app) async {
    _app = app;
    if (app.offline || app.auth.currentUser == null) return;
    final desde = _marca;
    try {
      final r = await app.client.rpc<dynamic>('pendientes');
      final n = await app.client.rpc<dynamic>('avisos_sin_leer');
      // Algo se marcó mientras tanto: esta respuesta ya está vieja.
      if (desde != _marca) return;
      if (r is Map) _sinLeer = _desde(r);
      if (n is num) _avisos = n.toInt();
      notifyListeners();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'pendientes.refrescar');
    }
  }

  static SinLeer _desde(Map<dynamic, dynamic> r) {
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
  }

  void _cambiar(SinLeer s) {
    _marca++;
    _sinLeer = s;
    notifyListeners();
  }

  /// Un aviso leído (o varios).
  void avisosLeidos([int cuantos = 1]) {
    _marca++;
    _avisos = (_avisos - cuantos).clamp(0, 1 << 30);
    notifyListeners();
  }

  /// Todos los avisos leídos.
  void avisosTodosLeidos() {
    _marca++;
    _avisos = 0;
    notifyListeners();
  }

  /// Se abrieron los mensajes del rebaño o de amigos.
  void mensajesLeidos({required bool rebano}) => _cambiar(
    rebano ? _sinLeer.copiar(rebano: 0) : _sinLeer.copiar(amigos: 0),
  );

  /// Tareas del rebaño hechas.
  void retoDiaHecho() => _cambiar(_sinLeer.copiar(retoDia: false));
  void retoHecho() => _cambiar(_sinLeer.copiar(reto: false));
  void examenHecho() => _cambiar(_sinLeer.copiar(examen: false));
  void competenciaHecha() => _cambiar(_sinLeer.copiar(competencia: false));

  /// Se respondió una solicitud de amistad, un pedido o una invitación.
  void amistadRespondida() => _cambiar(
    _sinLeer.copiar(amistad: (_sinLeer.amistad - 1).clamp(0, 1 << 30)),
  );
  void solicitudRespondida() => _cambiar(
    _sinLeer.copiar(solicitudes: (_sinLeer.solicitudes - 1).clamp(0, 1 << 30)),
  );
  void invitacionRespondida() => _cambiar(
    _sinLeer.copiar(
      invitacionesRebano: (_sinLeer.invitacionesRebano - 1).clamp(0, 1 << 30),
    ),
  );

  /// Se jugó un turno de desafío.
  void desafioJugado() => _cambiar(
    _sinLeer.copiar(desafios: (_sinLeer.desafios - 1).clamp(0, 1 << 30)),
  );
}
