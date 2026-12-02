import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import '../../core/ui/scene_text.dart';
import 'desafio_repository.dart';
import 'insignia.dart';
import 'liga.dart';
import 'mini_turno_screen.dart';
import '../../core/errores/errores.dart';
import 'boton_revancha.dart';
import 'portada_juego.dart';
import '../../core/servidor/mensajes_servidor.dart';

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
      title: '${amigo.nombre} es ${suya.nombre}',
      message:
          'Está en una liga más alta que la tuya (${mia.nombre}). '
          '¿Seguro que quieres desafiarlo?',
      picture: Insignia(suya, size: 110),
      confirmLabel: 'Desafiar',
      cancelLabel: 'Mejor no',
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
    MaterialPageRoute<void>(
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
  title: 'No se puede desafiar',
  // Primero el texto del servidor (así un bloqueo nuevo se explica sin
  // compilar); si no tiene, el de siempre.
  message:
      MensajesServidor.textoDe(motivo) ??
      switch (motivo) {
        'queue_full' =>
          'Ya tienes 3 desafíos esperando. Cuando uno se juegue o venza, '
              'podrás desafiar de nuevo.',
        'jugaron' =>
          'Ya jugaron hoy. Podrás desafiar a $nombre de nuevo ${_cuando(libre)}.',
        'rechazo' =>
          '$nombre no aceptó tu último desafío. Podrás desafiarlo de nuevo '
              '${_cuando(libre)}.',
        'open' || 'pendiente' => 'Ya tienen un desafío sin terminar.',
        'too_young' || 'no_juega' => '$nombre todavía no juega a este juego.',
        _ => 'Intenta de nuevo en un rato.',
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
Future<JuegoDesafio?> elegirJuego(
  BuildContext context, {
  String titulo = '¿A qué juego lo desafías?',
}) {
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
              titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(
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
        title: 'Sin rival por ahora',
        message: motivo == 'too_young'
            ? 'Los desafíos son para quienes ya leen las preguntas.'
            : 'No hay rivales libres en este momento. Prueba más tarde o '
                  'desafía a un amigo.',
      );
    }
    return false;
  }
  final nombre = (r['rival_nombre'] as String?) ?? 'tu rival';
  await showGameDialog(
    context,
    title: '¡Tu rival es $nombre!',
    message: juego.reglas,
    confirmLabel: '¡A jugar!',
  );
  if (!context.mounted) return false;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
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
  final amigo = amigos.where((a) => a.pid == pid).firstOrNull;
  if (amigo == null) return;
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
  if (amigo == null) return;
  if (!amigo.puedeRevancha(juego)) {
    await _noSePuede(context, amigo.estado, amigo.nombre, amigo.libreDesde);
    return;
  }
  await desafiarAmigo(context, juego, amigo, misPerlas: 0, revancha: true);
}

/// «en 5 h» o «en 30 min».
String _cuando(DateTime? hora) {
  if (hora == null) return 'más tarde';
  final falta = hora.toLocal().difference(DateTime.now());
  if (falta.inMinutes < 60) {
    return 'en ${falta.inMinutes.clamp(1, 59)} min';
  }
  return 'en ${(falta.inMinutes / 60).ceil()} h';
}

/// Elegir a qué amigo desafiar en Trivia o en ¡A girar!.
class ElegirAmigoScreen extends StatefulWidget {
  const ElegirAmigoScreen({super.key, required this.juego});

  final JuegoDesafio juego;

  @override
  State<ElegirAmigoScreen> createState() => _ElegirAmigoScreenState();
}

class _ElegirAmigoScreenState extends State<ElegirAmigoScreen> {
  Future<(List<AmigoDesafio>, int)>? _datos;

  /// Las etiquetas «En 5 h» se actualizan solas.
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    DesafioRepository.cambios.addListener(_recargar);
    _reloj = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    DesafioRepository.cambios.removeListener(_recargar);
    _reloj?.cancel();
    super.dispose();
  }

  void _recargar() {
    if (mounted) setState(() => _datos = _cargar());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _datos ??= _cargar();
  }

  Future<(List<AmigoDesafio>, int)> _cargar() async {
    final repo = DesafioRepository(AppScope.of(context).client);
    final perlas = await misPerlas(context);
    final amigos = await repo.amigos(widget.juego);
    return (amigos, perlas);
  }

  Future<void> _desafiar(AmigoDesafio a, int misPerlas) async {
    final jugado = await desafiarAmigo(
      context,
      widget.juego,
      a,
      misPerlas: misPerlas,
      revancha: a.puedeRevancha(widget.juego),
    );
    if (jugado && mounted) Navigator.of(context).pop();
  }

  Future<void> _azar() async {
    final jugado = await desafiarAzar(context, widget.juego);
    if (jugado && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              GameTopBar(title: 'Desafiar · ${widget.juego.nombre}'),
              Expanded(
                child: FutureBuilder<(List<AmigoDesafio>, int)>(
                  future: _datos,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snap.hasError || snap.data == null) {
                      return const SinCopiaAviso(
                        texto:
                            'Para desafiar a un amigo hace falta conexión a '
                            'internet.',
                      );
                    }
                    final (amigos, misPerlas) = snap.data!;
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                      children: [
                        SceneText(
                          playful
                              ? '¡ELIGE A QUIÉN DESAFIAR!'
                              : 'Elige a quién desafiar',
                          fontSize: playful ? 22 : 18,
                          letterSpacing: playful ? 1.5 : 0.3,
                          textAlign: playful
                              ? TextAlign.center
                              : TextAlign.start,
                        ),
                        const SizedBox(height: 6),
                        SceneText(
                          widget.juego.reglas,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                        const SizedBox(height: 14),
                        AppButton(
                          label: 'Rival al azar',
                          color: PlayfulColors.purple,
                          onPressed: _azar,
                        ),
                        const SizedBox(height: 8),
                        const SceneText(
                          'Alguien de tu liga, aunque no sea tu amigo.',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                        const SizedBox(height: 14),
                        if (amigos.isEmpty)
                          const SinCopiaAviso(
                            texto:
                                'Todavía no tienes amigos. Agrégalos en '
                                'Amigos y desafíos para poder desafiarlos.',
                          ),
                        for (final a in amigos)
                          _FilaAmigo(
                            amigo: a,
                            juego: widget.juego,
                            onDesafiar: () => _desafiar(a, misPerlas),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilaAmigo extends StatelessWidget {
  const _FilaAmigo({
    required this.amigo,
    required this.juego,
    required this.onDesafiar,
  });

  final AmigoDesafio amigo;
  final JuegoDesafio juego;
  final VoidCallback onDesafiar;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final liga = Liga.dePerlas(amigo.perlas);
    final revancha = amigo.puedeRevancha(juego);
    final String? estado = revancha
        ? null
        : switch (amigo.estado) {
            'pendiente' => 'Tienen un desafío en curso',
            'jugaron' => 'Ya jugaron hoy · ${_cuando(amigo.libreDesde)}',
            'rechazo' => 'No aceptó tu desafío · ${_cuando(amigo.libreDesde)}',
            'no_juega' => 'Todavía no juega a este juego',
            _ => null,
          };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: e.tarjeta(),
        child: Row(
          children: [
            PlayerAvatar(
              characterId: amigo.personaje,
              colorId: amigo.color,
              size: 48,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    amigo.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: e.nombre,
                  ),
                  Row(
                    children: [
                      Insignia(liga, size: 26),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          liga.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: e.suave,
                        ),
                      ),
                    ],
                  ),
                  if (estado != null)
                    Text(
                      estado,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            if (revancha) ...[
              const SizedBox(width: 10),
              BotonRevancha(hasta: amigo.libreDesde, onTap: onDesafiar),
            ] else if (estado == null) ...[
              const SizedBox(width: 10),
              SizedBox(
                width: 120,
                child: AppButton(
                  label: 'Desafiar',
                  // Sin conexión, gris (al tocar explica que hace falta).
                  color: AppScope.of(context).offline
                      ? Colors.grey.shade400
                      : PlayfulColors.orange,
                  compact: true,
                  onPressed: onDesafiar,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
