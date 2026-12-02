import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/offline/copia_local.dart';
import '../../core/push/push_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import '../../core/ui/scene_text.dart';
import '../desafio/desafio_repository.dart';
import '../desafio/elegir_amigo_screen.dart';
import '../desafio/insignia.dart';
import '../desafio/perfil_jugador_screen.dart';
import '../desafio/perla.dart';
import '../desafio/liga.dart';
import 'mensajes.dart';
import 'rebano_datos.dart';

/// Mi rebaño: su rango y sus perlas (las que ganan todos los miembros en
/// desafíos), el código para invitar y los miembros, que se pueden desafiar
/// aunque no sean amigos. Sin rebaño: crear uno, entrar con un código o
/// aceptar una invitación.
class RebanoScreen extends StatefulWidget {
  const RebanoScreen({super.key});

  @override
  State<RebanoScreen> createState() => _RebanoScreenState();
}

class _RebanoScreenState extends State<RebanoScreen> {
  Future<(DatosRebano, bool)?>? _datos;
  bool _ocupado = false;

  /// Mensajes del rebaño sin leer (el numerito del sobre).
  int _sinLeer = 0;

  /// Con quién hay un desafío abierto o recién jugado (botón apagado).
  Map<String, EstadoDesafio> _desafiosCon = const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_datos == null) {
      _datos = _cargar();
      unawaited(_contarMensajes());
    }
  }

  Future<void> _contarMensajes() async {
    final s = await SinLeer.pedir(context);
    if (mounted) setState(() => _sinLeer = s.rebano);
  }

  Future<void> _mensajes() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const MensajesScreen(rebano: true),
      ),
    );
    if (mounted) await _contarMensajes();
  }

  Future<void> _responderPedido(Solicitud s, bool aceptar) async {
    final r = await _llamar('rebano_solicitud_responder', {
      'p_user': s.pid,
      'p_aceptar': aceptar,
    });
    if (r?['ok'] == true && aceptar && mounted) {
      showGameToast(context, '¡${s.nombre} ya es parte del rebaño!');
    }
  }

  Future<(DatosRebano, bool)?> _cargar() async {
    final app = AppScope.of(context);
    final c = await CopiaLocal.traer(
      app,
      'rebano',
      () => app.client.rpc<Object?>('rebano_mio'),
    );
    if (c == null) return null;
    if (!c.guardada) {
      try {
        _desafiosCon = await DesafioRepository(app.client).estados();
      } catch (_) {
        // Sin esa lista los botones quedan como siempre; el servidor igual
        // no deja repetir el desafío.
      }
    }
    return (DatosRebano(c.datos), c.guardada);
  }

  Future<void> _recargar() async {
    final f = _cargar();
    setState(() => _datos = f);
    await f;
  }

  /// Llama a una función del servidor y, si sale bien, recarga.
  Future<Map<String, dynamic>?> _llamar(
    String fn, [
    Map<String, dynamic>? params,
  ]) async {
    if (_ocupado) return null;
    setState(() => _ocupado = true);
    Map<String, dynamic>? r;
    try {
      final res = await AppScope.of(context).client
          .rpc<dynamic>(fn, params: params);
      r = res is Map ? Map<String, dynamic>.from(res) : <String, dynamic>{};
    } catch (_) {
      if (mounted) await mostrarAvisoConexion(context);
    }
    if (mounted) setState(() => _ocupado = false);
    if (r != null && r['ok'] != true && mounted) {
      showGameToast(context, _motivo('${r['reason']}'));
    }
    if (r != null && r['ok'] == true && mounted) await _recargar();
    return r;
  }

  static String _motivo(String m) => switch (m) {
    'nombre_corto' => 'El nombre tiene que tener al menos 3 letras.',
    'nombre_usado' => 'Ya hay un rebaño con ese nombre. Prueba con otro.',
    'ya_tienes' => 'Ya estás en un rebaño.',
    'ya_tiene' => 'Ese jugador ya está en un rebaño.',
    'lleno' => 'Ese rebaño ya está completo.',
    'no_existe' => 'No hay ningún rebaño con ese código en tu grupo de edad.',
    'other_group' => 'Solo puedes invitar a jugadores de tu grupo de edad.',
    'ya_invitado' => 'Ya lo invitaste: falta que responda.',
    _ => 'No se pudo. Intenta de nuevo.',
  };

  Future<void> _crear() async {
    final nombre = await _pedirTexto(
      context,
      titulo: 'Nombre de tu rebaño',
      pista: 'Por ejemplo: Los del Jordán',
      boton: 'Crear rebaño',
      largo: 24,
    );
    if (nombre == null || !mounted) return;
    final r = await _llamar('rebano_crear', {'p_nombre': nombre});
    if (r?['ok'] == true && mounted) {
      showGameToast(context, '¡Tu rebaño «$nombre» ya está listo!');
    }
  }

  Future<void> _unirme() async {
    final codigo = await _pedirTexto(
      context,
      titulo: 'Código del rebaño',
      pista: '#REB-XXXX',
      boton: 'Entrar',
      largo: 12,
    );
    if (codigo == null || !mounted) return;
    final r = await _llamar('rebano_unirse', {'p_codigo': codigo});
    if (r?['ok'] == true && mounted) {
      showGameToast(context, '¡Entraste a «${r!['nombre']}»!');
    }
  }

  Future<void> _invitar() async {
    final app = AppScope.of(context);
    List<Map<String, dynamic>> amigos;
    // Los ya invitados (sin responder) no se pueden invitar otra vez.
    Set<String> invitados;
    try {
      final rows = await app.client.rpc<List<dynamic>>('list_players');
      amigos = [
        for (final r in rows)
          if ((r as Map)['friend'] == 'friends') Map<String, dynamic>.from(r),
      ];
      final ya = await app.client.rpc<List<dynamic>>('rebano_invitados');
      invitados = {for (final x in ya) '$x'};
    } catch (_) {
      if (mounted) await mostrarAvisoConexion(context);
      return;
    }
    if (!mounted) return;
    final pid = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            children: [
              const Text(
                'Invitar a un amigo',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'A los demás jugadores les puedes pasar el código del rebaño.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              if (amigos.isEmpty)
                const Text(
                  'Todavía no tienes amigos para invitar.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              for (final a in amigos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      PlayerAvatar(
                        characterId:
                            (a['character_id'] as String?) ?? 'ovejita',
                        colorId: a['avatar_color'] as String?,
                        size: 40,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          (a['name'] as String?) ?? 'Jugador',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 110,
                        child: AppButton(
                          label: invitados.contains(a['pid'])
                              ? 'Invitado'
                              : 'Invitar',
                          color: PlayfulColors.blue,
                          compact: true,
                          onPressed: invitados.contains(a['pid'])
                              ? null
                              : () =>
                                    Navigator.pop(context, a['pid'] as String?),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (pid == null || !mounted) return;
    final r = await _llamar('rebano_invitar', {'p_user': pid});
    if (r?['ok'] == true && mounted) {
      unawaited(PushService.notify('rebano', {'to': pid}));
      showGameToast(context, 'Invitación enviada.');
    }
  }

  Future<void> _responder(InvitacionRebano i, bool aceptar) async {
    await _llamar('rebano_responder', {'p_rebano': i.id, 'p_aceptar': aceptar});
  }

  Future<void> _salir(Rebano r) async {
    final ultimo = r.miembros.length <= 1;
    final si = await showGameDialog(
      context,
      title: '¿Salir de «${r.nombre}»?',
      message: ultimo
          ? 'Eres el último del rebaño: si sales, el rebaño se borra.'
          : 'Tus perlas dejan de sumar para este rebaño.'
                '${r.soyDueno ? ' El mando pasa al miembro más antiguo.' : ''}',
      confirmLabel: 'Salir',
      cancelLabel: 'Quedarme',
      confirmColor: PlayfulColors.red,
    );
    if (si && mounted) await _llamar('rebano_salir');
  }

  Future<void> _opciones(MiembroRebano m) async {
    final elegido = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                m.nombre,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'Pasarle el mando',
                color: PlayfulColors.blue,
                onPressed: () => Navigator.pop(context, 'mando'),
              ),
              const SizedBox(height: 10),
              AppButton(
                label: 'Sacar del rebaño',
                color: PlayfulColors.red,
                onPressed: () => Navigator.pop(context, 'sacar'),
              ),
            ],
          ),
        ),
      ),
    );
    if (elegido == null || !mounted) return;
    final si = await showGameDialog(
      context,
      title: elegido == 'mando'
          ? '¿${m.nombre} será el pastor?'
          : '¿Sacar a ${m.nombre}?',
      message: elegido == 'mando'
          ? 'Va a poder sacar miembros y pasar el mando. Tú sigues en el '
                'rebaño.'
          : 'Sus perlas dejan de sumar para el rebaño.',
      confirmLabel: elegido == 'mando' ? 'Pasar el mando' : 'Sacar',
      cancelLabel: 'Volver',
      confirmColor: elegido == 'mando' ? PlayfulColors.blue : PlayfulColors.red,
    );
    if (!si || !mounted) return;
    await _llamar(elegido == 'mando' ? 'rebano_pasar_mando' : 'rebano_sacar', {
      'p_user': m.pid,
    });
  }

  void _perfil(Rebano r, MiembroRebano m) {
    final ids = [for (final x in r.miembros) x.pid];
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              PerfilJugadorScreen(jugadores: ids, inicial: ids.indexOf(m.pid)),
        ),
      ),
    );
  }

  Future<void> _desafiar(MiembroRebano m) async {
    await desafiarDesdeAmigos(context, m.pid);
    if (mounted) await _recargar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              const GameTopBar(title: 'Mi rebaño'),
              Expanded(
                child: AbsorbPointer(
                  absorbing: _ocupado,
                  child: FutureBuilder<(DatosRebano, bool)?>(
                    future: _datos,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final d = snap.data;
                      if (snap.hasError || d == null) {
                        return const SinCopiaAviso(
                          texto:
                              'Tu rebaño se descarga la primera vez que entras '
                              'con conexión.',
                        );
                      }
                      final (datos, guardada) = d;
                      final rebano = datos.rebano;
                      return RefreshIndicator(
                        onRefresh: _recargar,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                          children: [
                            if (guardada)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 8),
                                child: CopiaGuardadaAviso(
                                  texto:
                                      'Sin conexión: ves la última copia de tu '
                                      'rebaño.',
                                ),
                              ),
                            if (rebano == null)
                              ..._sinRebano(datos, guardada)
                            else
                              ..._conRebano(datos, rebano, guardada),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _sinRebano(DatosRebano d, bool guardada) {
    final e = EstiloDesafio.de(context);
    return [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: e.tarjeta(),
        child: Column(
          children: [
            SizedBox(
              height: 90,
              child: EmblemaRebano(rango: d.rangos.de(1), size: 90),
            ),
            const SizedBox(height: 8),
            Text(
              'Juntos suman más',
              style: e.nombre,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'En un rebaño se pueden desafiar aunque no sean amigos, y cada '
              'perla que gana un miembro suma para todo el rebaño. Así suben '
              'de rango y compiten en el ranking de rebaños. Hasta '
              '${d.maxMiembros} miembros.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: e.texto),
            ),
          ],
        ),
      ),
      if (d.invitaciones.isNotEmpty) ...[
        _titulo('Te invitaron'),
        for (final i in d.invitaciones)
          _Tarjeta(
            destacar: true,
            izquierda: EmblemaRebano(rango: d.rangos.de(i.rango), size: 48),
            titulo: i.nombre,
            detalle:
                'Te invita ${i.de} · ${i.miembros} '
                '${i.miembros == 1 ? 'miembro' : 'miembros'}',
            extra: PerlaCuenta(i.perlas, size: 20, color: e.texto),
            accion: guardada
                ? null
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _boton(
                        'Aceptar',
                        PlayfulColors.green,
                        () => _responder(i, true),
                      ),
                      const SizedBox(height: 6),
                      _boton(
                        'Rechazar',
                        PlayfulColors.red,
                        () => _responder(i, false),
                      ),
                    ],
                  ),
          ),
      ],
      if (!guardada) ...[
        const SizedBox(height: 16),
        AppButton(
          label: 'Crear un rebaño',
          color: PlayfulColors.green,
          onPressed: _crear,
        ),
        const SizedBox(height: 12),
        AppButton(
          label: 'Entrar con un código',
          color: PlayfulColors.blue,
          onPressed: _unirme,
        ),
      ],
    ];
  }

  List<Widget> _conRebano(DatosRebano d, Rebano r, bool guardada) {
    final e = EstiloDesafio.de(context);
    final rango = d.rangos.de(r.rango);
    final siguiente = d.rangos.siguiente(r.rango);
    final lleno = r.miembros.length >= d.maxMiembros;
    return [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: e.tarjeta(destacar: true),
        child: Row(
          children: [
            EmblemaRebano(rango: rango, size: 84),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          r.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: e.nombre,
                        ),
                      ),
                      if (!guardada)
                        SobreBoton(
                          cuenta: _sinLeer,
                          onTap: _mensajes,
                          size: 44,
                        ),
                    ],
                  ),
                  Row(
                    children: [
                      PerlaCuenta(r.perlas, size: 30, color: e.texto),
                      if (r.puesto case final puesto?) ...[
                        const SizedBox(width: 10),
                        Text('Puesto $puesto', style: e.suave),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: d.rangos.progreso(r.rango, r.perlas),
                      minHeight: 10,
                      backgroundColor: AppColors.apagado,
                      color: e.acento,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    siguiente == null
                        ? '¡El rango más alto!'
                        : 'Faltan ${siguiente.desde - r.perlas} perlas para '
                              '${siguiente.nombre}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: e.texto,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      _Tarjeta(
        titulo: '#${r.codigo}',
        detalle: 'Código del rebaño: pásalo para que entren',
        accion: _boton('Copiar', PlayfulColors.blue, () async {
          await Clipboard.setData(ClipboardData(text: '#${r.codigo}'));
          if (mounted) showGameToast(context, 'Código copiado: #${r.codigo}');
        }),
      ),
      if (!guardada && !lleno) ...[
        const SizedBox(height: 4),
        AppButton(
          label: 'Invitar amigos',
          color: PlayfulColors.green,
          onPressed: _invitar,
        ),
      ],
      if (r.solicitudes.isNotEmpty && !guardada) ...[
        _titulo('Quieren entrar'),
        for (final s in r.solicitudes)
          _Tarjeta(
            destacar: true,
            izquierda: PlayerAvatar(
              characterId: s.personaje,
              colorId: s.color,
              size: 44,
            ),
            titulo: s.nombre,
            detalle: '',
            extra: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Insignia(Liga.dePerlas(s.perlas), size: 24),
                const SizedBox(width: 6),
                PerlaCuenta(s.perlas, size: 18, color: e.texto),
              ],
            ),
            accion: lleno
                ? null
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _boton(
                        'Aceptar',
                        PlayfulColors.green,
                        () => _responderPedido(s, true),
                      ),
                      const SizedBox(height: 6),
                      _boton(
                        'Rechazar',
                        PlayfulColors.red,
                        () => _responderPedido(s, false),
                      ),
                    ],
                  ),
          ),
      ],
      _titulo('Miembros ${r.miembros.length}/${d.maxMiembros}'),
      for (final (i, m) in r.miembros.indexed)
        _Tarjeta(
          destacar: m.esYo,
          izquierda: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 28, child: SceneText('${i + 1}', fontSize: 18)),
              GestureDetector(
                onTap: () => _perfil(r, m),
                child: PlayerAvatar(
                  characterId: m.personaje,
                  colorId: m.color,
                  size: 44,
                ),
              ),
            ],
          ),
          titulo: m.esYo ? '${m.nombre} (tú)' : m.nombre,
          detalle: [
            if (m.esDueno) 'Pastor',
            if (m.online) 'En línea',
          ].join(' · '),
          extra: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Insignia(Liga.dePerlas(m.perlasLiga), size: 24),
              const SizedBox(width: 6),
              PerlaCuenta(m.perlas, size: 20, color: e.texto),
            ],
          ),
          accion: guardada || m.esYo
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _boton(
                      _desafiosCon[m.pid]?.etiqueta ?? 'Desafiar',
                      PlayfulColors.orange,
                      _desafiosCon.containsKey(m.pid)
                          ? null
                          : () => _desafiar(m),
                    ),
                    if (r.soyDueno) ...[
                      const SizedBox(height: 6),
                      _boton(
                        'Opciones',
                        PlayfulColors.purple,
                        () => _opciones(m),
                      ),
                    ],
                  ],
                ),
        ),
      if (!guardada) ...[
        const SizedBox(height: 14),
        AppButton(
          label: 'Salir del rebaño',
          color: PlayfulColors.red,
          compact: true,
          onPressed: () => _salir(r),
        ),
      ],
    ];
  }

  Widget _titulo(String texto) {
    final playful = AppStyleData.of(context).isPlayful;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: SceneText(
        playful ? texto.toUpperCase() : texto,
        fontSize: playful ? 18 : 17,
        letterSpacing: playful ? 1 : 0.3,
        textAlign: playful ? TextAlign.center : TextAlign.start,
      ),
    );
  }

  Widget _boton(String texto, Color color, VoidCallback? onTap) => SizedBox(
    width: 110,
    child: AppButton(
      label: texto,
      color: color,
      compact: true,
      onPressed: onTap,
    ),
  );
}

/// Emblema del rango de un rebaño (sin imagen todavía, la insignia base).
class EmblemaRebano extends StatelessWidget {
  const EmblemaRebano({super.key, required this.rango, this.size = 72});

  final RangoRebano? rango;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: GameImage(rango?.emblema ?? 'assets/rebanos/rango-1.png'),
  );
}

/// Tarjeta con lo de la izquierda, título, detalle y una acción.
class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.titulo,
    required this.detalle,
    this.izquierda,
    this.accion,
    this.extra,
    this.destacar = false,
  });

  final String titulo;
  final String detalle;
  final Widget? izquierda;

  /// Debajo del texto (por ejemplo, las perlas).
  final Widget? extra;
  final Widget? accion;
  final bool destacar;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: e.tarjeta(destacar: destacar),
        child: Row(
          children: [
            if (izquierda case final w?) ...[w, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: e.nombre,
                  ),
                  if (detalle.isNotEmpty)
                    Text(
                      detalle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: e.suave,
                    ),
                  if (extra case final w?) ...[const SizedBox(height: 2), w],
                ],
              ),
            ),
            if (accion case final a?) ...[const SizedBox(width: 10), a],
          ],
        ),
      ),
    );
  }
}

/// Pide un texto corto (nombre del rebaño o código) en una hoja de abajo.
Future<String?> _pedirTexto(
  BuildContext context, {
  required String titulo,
  required String pista,
  required String boton,
  required int largo,
}) => showModalBottomSheet<String>(
  context: context,
  backgroundColor: Colors.white,
  isScrollControlled: true,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (_) =>
      _HojaTexto(titulo: titulo, pista: pista, boton: boton, largo: largo),
);

class _HojaTexto extends StatefulWidget {
  const _HojaTexto({
    required this.titulo,
    required this.pista,
    required this.boton,
    required this.largo,
  });

  final String titulo;
  final String pista;
  final String boton;
  final int largo;

  @override
  State<_HojaTexto> createState() => _HojaTextoState();
}

class _HojaTextoState extends State<_HojaTexto> {
  final _control = TextEditingController();

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  void _listo() {
    final t = _control.text.trim();
    if (t.isNotEmpty) Navigator.pop(context, t);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      24,
      20,
      24,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.titulo,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _control,
          autofocus: true,
          maxLength: widget.largo,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: (_) => _listo(),
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
          decoration: InputDecoration(
            hintText: widget.pista,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.goldSoft),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.gold, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 8),
        AppButton(
          label: widget.boton,
          color: PlayfulColors.green,
          onPressed: _listo,
        ),
      ],
    ),
  );
}
