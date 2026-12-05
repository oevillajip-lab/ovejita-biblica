// Desafiar: a un amigo, al azar, desde Amigos y la revancha (con sus avisos).
part of '../elegir_amigo_screen.dart';

/// Desafía a [amigo] en [juego]: si está en una liga más alta, primero lo
/// avisa; después crea el desafío y abre el turno (el que desafía juega
/// primero). Devuelve true si se jugó.
Future<bool> desafiarAmigo(
  BuildContext context,
  JuegoDesafio juego,
  AmigoDesafio amigo, {
  required int misPerlas,
  bool revancha = false,
}) async {
  if (!await conConexionParaDesafiar(context) || !context.mounted) return false;
  final suya = Liga.dePerlas(amigo.perlas);
  final mia = Liga.dePerlas(misPerlas);
  // En la revancha ya se conocen: no se avisa de la liga.
  if (!revancha && suya.ligaIndex > mia.ligaIndex) {
    final seguro = await showGameDialog(
      context,
      title: Interfaz.f('desafio.desafiar.es', '{1} es {2}', [
        amigo.nombre,
        suya.nombre,
      ]),
      message: Interfaz.f(
        'desafio.desafiar.esta_en_una_liga_mas_alta',
        'Está en una liga más alta que la tuya ({1}). ¿Seguro que quieres desafiarlo?',
        [mia.nombre],
      ),
      picture: Insignia(suya, size: 110),
      confirmLabel: Interfaz.t('desafio.desafiar.desafiar', 'Desafiar'),
      cancelLabel: Interfaz.t('desafio.desafiar.mejor_no', 'Mejor no'),
    );
    if (!seguro || !context.mounted) return false;
  }
  final repo = DesafioRepository(AppScope.of(context).client);
  Map<String, dynamic> r;
  try {
    r = await repo.crear(amigo.pid, juego);
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'elegir_amigo_screen.desafiarAmigo');
    if (context.mounted) await mostrarAvisoConexion(context);
    return false;
  }
  if (!context.mounted) return false;
  if (r['ok'] != true) {
    await _noSePuede(
      context,
      '${r['reason']}',
      amigo.nombre,
      DateTime.tryParse('${r['libre_desde']}'),
    );
    return false;
  }
  await Navigator.of(context).push(
    RutaServidor<void>(
      builder: (_) => pantallaDeTurno(
        desafioId: (r['id'] as num).toInt(),
        juego: juego,
        otroNombre: amigo.nombre,
      ),
    ),
  );
  return true;
}

/// Por qué no se puede desafiar ahora.
Future<void> _noSePuede(
  BuildContext context,
  String motivo,
  String nombre,
  DateTime? libre,
) => showGameDialog(
  context,
  title: Interfaz.t(
    'desafio.desafiar.no_se_puede_desafiar',
    'No se puede desafiar',
  ),
  // Primero el texto del servidor (así un bloqueo nuevo se explica sin
  // compilar); si no tiene, el de siempre.
  message:
      MensajesServidor.textoDe(motivo) ??
      switch (motivo) {
        'queue_full' => Interfaz.t(
          'desafio.desafiar.ya_tienes_3_desafios_esperando_cuando',
          'Ya tienes 3 desafíos esperando. Cuando uno se juegue o venza, podrás desafiar de nuevo.',
        ),
        'jugaron' => Interfaz.f(
          'desafio.desafiar.ya_jugaron_hoy_podras_desafiar_a',
          'Ya jugaron hoy. Podrás desafiar a {1} de nuevo {2}.',
          [nombre, _cuando(libre)],
        ),
        'rechazo' => Interfaz.f(
          'desafio.desafiar.no_acepto_tu_ultimo_desafio_podras',
          '{1} no aceptó tu último desafío. Podrás desafiarlo de nuevo {2}.',
          [nombre, _cuando(libre)],
        ),
        'open' || 'pendiente' => Interfaz.t(
          'desafio.desafiar.ya_tienen_un_desafio_sin_terminar',
          'Ya tienen un desafío sin terminar.',
        ),
        'too_young' || 'no_juega' => Interfaz.f(
          'desafio.desafiar.todavia_no_juega_a_este_juego',
          '{1} todavía no juega a este juego.',
          [nombre],
        ),
        _ => Interfaz.t(
          'desafio.desafiar.intenta_de_nuevo_en_un_rato',
          'Intenta de nuevo en un rato.',
        ),
      },
);

/// Mis perlas ganadas en total.
Future<int> misPerlas(BuildContext context) async {
  final app = AppScope.of(context);
  final yo = app.auth.currentUser?.id;
  if (yo == null) return 0;
  final r = await app.client.rpc<dynamic>(
    'perfil_jugador',
    params: {'p_user': yo},
  );
  return r is Map ? (r['perlas'] as num?)?.toInt() ?? 0 : 0;
}

/// Pregunta a qué juego es el desafío (null si se cierra).
Future<JuegoDesafio?> elegirJuego(BuildContext context, {String? titulo}) {
  final elTitulo =
      titulo ??
      Interfaz.t(
        'desafio.desafiar.a_que_juego_lo_desafias',
        '¿A qué juego lo desafías?',
      );
  // De 3 a 6 años: solo minijuegos (las preguntas piden leer).
  final lee = AppScope.of(context).ageGroup.readsText;
  final juegos = [
    for (final j in JuegoDesafio.values)
      if (lee || j.esMinijuego) j,
  ];
  return showModalBottomSheet<JuegoDesafio>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              elTitulo,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            // Portada de cada juego con su nombre abajo.
            GrillaJuegos(
              juegos: juegos,
              alto: 0.85,
              portada: (j) => PortadaJuego(
                juego: j,
                onTap: () => Navigator.pop(context, j),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Desafía a un rival al azar de mi grupo de edad y de liga parecida (no
/// hace falta que sea amigo). Juega primero quien desafía. Devuelve true si
/// se jugó.
Future<bool> desafiarAzar(BuildContext context, JuegoDesafio juego) async {
  if (!await conConexionParaDesafiar(context) || !context.mounted) return false;
  final repo = DesafioRepository(AppScope.of(context).client);
  Map<String, dynamic> r;
  try {
    r = await repo.azar(juego);
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'elegir_amigo_screen.desafiarAzar');
    if (context.mounted) await mostrarAvisoConexion(context);
    return false;
  }
  if (!context.mounted) return false;
  if (r['ok'] != true) {
    final motivo = '${r['reason']}';
    if (motivo == 'queue_full') {
      await _noSePuede(context, motivo, '', null);
    } else {
      await showGameDialog(
        context,
        title: Interfaz.t(
          'desafio.desafiar.sin_rival_por_ahora',
          'Sin rival por ahora',
        ),
        message: motivo == 'too_young'
            ? Interfaz.t(
                'desafio.desafiar.los_desafios_son_para_quienes_ya',
                'Los desafíos son para quienes ya leen las preguntas.',
              )
            : Interfaz.t(
                'desafio.desafiar.no_hay_rivales_libres_en_este',
                'No hay rivales libres en este momento. Prueba más tarde o desafía a un amigo.',
              ),
      );
    }
    return false;
  }
  final nombre =
      (r['rival_nombre'] as String?) ??
      Interfaz.t('desafio.desafiar.tu_rival', 'tu rival');
  await showGameDialog(
    context,
    title: Interfaz.f('desafio.desafiar.tu_rival_es', '¡Tu rival es {1}!', [
      nombre,
    ]),
    message: juego.reglas,
    confirmLabel: Interfaz.t('desafio.desafiar.a_jugar', '¡A jugar!'),
  );
  if (!context.mounted) return false;
  await Navigator.of(context).push(
    RutaServidor<void>(
      builder: (_) => pantallaDeTurno(
        desafioId: (r['id'] as num).toInt(),
        juego: juego,
        otroNombre: nombre,
      ),
    ),
  );
  return true;
}

/// Desde Amigos: elige el juego y desafía a ese amigo.
Future<void> desafiarDesdeAmigos(BuildContext context, String pid) async {
  final juego = await elegirJuego(context);
  if (juego == null || !context.mounted) return;
  final repo = DesafioRepository(AppScope.of(context).client);
  List<AmigoDesafio> amigos;
  int perlas;
  try {
    amigos = await repo.amigos(juego);
    if (!context.mounted) return;
    perlas = await misPerlas(context);
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'elegir_amigo_screen.desafiarDesdeAmigos');
    if (context.mounted) await mostrarAvisoConexion(context);
    return;
  }
  if (!context.mounted) return;
  var amigo = amigos.where((a) => a.pid == pid).firstOrNull;
  // No es amigo ni del rebaño: se lo busca igual (cualquiera de mi edad, si
  // el servidor lo permite).
  if (amigo == null) {
    try {
      amigo = await repo.jugador(juego, pid);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'elegir_amigo_screen.desafiarDesdeAmigos');
      if (context.mounted) await mostrarAvisoConexion(context);
      return;
    }
    if (!context.mounted) return;
    if (amigo == null) {
      await showGameDialog(
        context,
        title: Interfaz.t(
          'desafio.desafiar.no_se_puede_desafiar_2',
          'No se puede desafiar',
        ),
        message: Interfaz.t(
          'desafio.desafiar.a_este_jugador_no_lo_puedes',
          'A este jugador no lo puedes desafiar.',
        ),
      );
      return;
    }
  }
  if (amigo.estado != 'libre' && !amigo.puedeRevancha(juego)) {
    await _noSePuede(context, amigo.estado, amigo.nombre, amigo.libreDesde);
    return;
  }
  await desafiarAmigo(
    context,
    juego,
    amigo,
    misPerlas: perlas,
    revancha: amigo.puedeRevancha(juego),
  );
}

/// Revancha (botón «Revancha · 23:59»): el mismo juego del desafío que me
/// hizo, sin elegir. El servidor decide si todavía vale.
Future<void> pedirRevancha(
  BuildContext context,
  String pid,
  JuegoDesafio juego,
) async {
  final repo = DesafioRepository(AppScope.of(context).client);
  List<AmigoDesafio> amigos;
  try {
    amigos = await repo.amigos(juego);
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'elegir_amigo_screen.pedirRevancha');
    if (context.mounted) await mostrarAvisoConexion(context);
    return;
  }
  if (!context.mounted) return;
  final amigo = amigos.where((a) => a.pid == pid).firstOrNull;
  if (amigo == null) {
    // Ya no hay revancha con este jugador (venció o ya se jugó): se avisa.
    await showGameDialog(
      context,
      title: Interfaz.t('desafio.desafiar.revancha', 'Revancha'),
      message: Interfaz.t(
        'desafio.desafiar.la_revancha_ya_no_esta_dispo',
        'La revancha ya no está disponible.',
      ),
    );
    return;
  }
  if (!amigo.puedeRevancha(juego)) {
    await _noSePuede(context, amigo.estado, amigo.nombre, amigo.libreDesde);
    return;
  }
  await desafiarAmigo(context, juego, amigo, misPerlas: 0, revancha: true);
}

/// «en 5 h» o «en 30 min».
String _cuando(DateTime? hora) {
  if (hora == null) {
    return Interfaz.t('desafio.desafiar.mas_tarde', 'más tarde');
  }
  final falta = hora.toLocal().difference(DateTime.now());
  if (falta.inMinutes < 60) {
    return Interfaz.f('desafio.desafiar.en_min', 'en {1} min', [
      falta.inMinutes.clamp(1, 59),
    ]);
  }
  return Interfaz.f('desafio.desafiar.en_h', 'en {1} h', [
    (falta.inMinutes / 60).ceil(),
  ]);
}
