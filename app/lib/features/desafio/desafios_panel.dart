import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/servidor/mensajes_servidor.dart';

import '../../core/ui/app_background.dart';
import '../../core/app_scope.dart';
import '../../core/offline/copia_local.dart';
import '../../core/push/push_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/player_avatar.dart';
import '../../core/ui/scene_text.dart';
import 'desafio_repository.dart';
import 'insignia.dart';
import 'resultado_screen.dart';
import 'mini_turno_screen.dart';
import '../../core/errores/errores.dart';
import '../../core/ui/diseno.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Mis desafíos (de un juego o de todos): los que me tocan, los que
/// esperan al otro y los resultados. Sin conexión muestra la última copia.
class DesafiosPanel extends StatefulWidget {
  const DesafiosPanel({
    super.key,
    this.juego,
    this.titulo = true,
    this.abrir,
    this.onPendientes,
  });

  /// Avisa los desafíos en los que me toca jugar (para mostrarlos arriba).
  final ValueChanged<List<Desafio>>? onPendientes;

  /// Desafío a abrir apenas carga la lista (al tocar su notificación): su
  /// resultado (con la revancha) o, si me toca, mi turno.
  final int? abrir;

  /// Solo los de este juego (null: todos).
  final JuegoDesafio? juego;
  final bool titulo;

  @override
  State<DesafiosPanel> createState() => DesafiosPanelState();
}

class DesafiosPanelState extends State<DesafiosPanel> {
  List<Desafio> _lista = const [];
  bool _guardada = false;

  /// Un desafío cambió (se jugó, se creó, se rechazó): la lista se pone al
  /// día sola, sin salir y volver.
  void _cambio() {
    if (mounted) unawaited(recargar());
  }

  @override
  void initState() {
    super.initState();
    DesafioRepository.cambios.addListener(_cambio);
  }

  @override
  void dispose() {
    DesafioRepository.cambios.removeListener(_cambio);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_cargado == null) unawaited(recargar());
  }

  Future<void>? _cargado;

  /// Vuelve a pedir la lista (por ejemplo, al volver de jugar).
  Future<void> recargar() {
    final app = AppScope.of(context);
    final repo = DesafioRepository(app.client);
    return _cargado = CopiaLocal.traer(app, 'desafios', repo.listaCruda).then((
      copia,
    ) {
      if (!mounted || copia == null) return;
      setState(() {
        _lista = DesafioRepository.desdeLista(copia.datos)
            .where((d) => widget.juego == null || d.juego == widget.juego)
            .toList();
        _guardada = copia.guardada;
      });
      widget.onPendientes?.call(
        _guardada ? const [] : _lista.where((d) => d.meToca).toList(),
      );
      _abrirPedido();
    });
  }

  bool _yaAbierto = false;

  /// El desafío de la notificación, una sola vez.
  void _abrirPedido() {
    final id = widget.abrir;
    if (id == null || _yaAbierto || _guardada) return;
    final d = _lista.where((x) => x.id == id).firstOrNull;
    if (d == null) return;
    _yaAbierto = true;
    if (d.meToca) {
      unawaited(
        _abrir(
          pantallaDeTurno(
            desafioId: d.id,
            juego: d.juego,
            otroNombre: d.otroNombre,
          ),
        ),
      );
    } else if (d.estado != 'anulado') {
      unawaited(_abrir(ResultadoScreen(desafio: d)));
    }
  }

  Future<void> _abrir(Widget pantalla) async {
    await Navigator.of(context)
        .push(RutaServidor<void>(builder: (_) => pantalla));
    if (mounted) await recargar();
  }

  Future<void> _rechazar(Desafio d) async {
    final si = await showGameDialog(
      context,
      title: Interfaz.t(
        'desafio.desafios_panel.rechazar_el_desafio',
        '¿Rechazar el desafío?',
      ),
      message: MensajesServidor.de(
        'texto_rechazo_desafio',
        Interfaz.t(
          'desafio.desafios_panel.nombre_no_gana_nada_y_podra',
          '{nombre} no gana nada y podrá desafiarte más tarde.',
        ),
      ).replaceAll('{nombre}', d.otroNombre),
      confirmLabel: Interfaz.t('desafio.desafios_panel.rechazar', 'Rechazar'),
      cancelLabel: Interfaz.t('desafio.desafios_panel.volver', 'Volver'),
    );
    if (!si || !mounted) return;
    final repo = DesafioRepository(AppScope.of(context).client);
    try {
      if (await repo.rechazar(d.id)) {
        unawaited(PushService.notify('desafio', {'desafio_id': d.id}));
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'desafios_panel.rechazar');
      if (mounted) {
        showGameToast(
          context,
          Interfaz.t(
            'desafio.desafios_panel.no_hay_conexion_intenta_de_n',
            'No hay conexión. Intenta de nuevo.',
          ),
        );
      }
    }
    if (mounted) await recargar();
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final visibles = _lista
        .where((d) => d.estado != 'anulado')
        .take(12)
        .toList();
    if (visibles.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.titulo)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
            child: SceneText(
              playful
                  ? Interfaz.t('desafio.desafios_panel.desafios', 'DESAFÍOS')
                  : Interfaz.t('desafio.desafios_panel.desafios_2', 'Desafíos'),
              fontSize: playful ? 22 : 18,
              letterSpacing: playful ? 1.5 : 0.3,
              textAlign: playful ? TextAlign.center : TextAlign.start,
            ),
          ),
        for (final grupo in _agrupar(visibles))
          if (grupo.length == 2)
            _Serie(revancha: grupo[0], original: grupo[1], fila: _fila)
          else
            _fila(grupo[0]),
      ],
    );
  }

  /// Abre mi turno en [d] (desde «¡Te toca!», arriba de la pantalla).
  Future<void> jugar(Desafio d) => _abrir(
    pantallaDeTurno(desafioId: d.id, juego: d.juego, otroNombre: d.otroNombre),
  );

  Widget _fila(Desafio d, {String? etiqueta}) => FilaDesafio(
    d: d,
    etiqueta: etiqueta,
    guardada: _guardada,
    onJugar: () => _abrir(
      pantallaDeTurno(
        desafioId: d.id,
        juego: d.juego,
        otroNombre: d.otroNombre,
      ),
    ),
    onRechazar: () => _rechazar(d),
    onVer: () => _abrir(ResultadoScreen(desafio: d)),
  );

  /// Junta cada revancha con su desafío original: [revancha, original].
  /// El resto va solo.
  static List<List<Desafio>> _agrupar(List<Desafio> lista) {
    final porId = {for (final d in lista) d.id: d};
    final usados = <int>{};
    final grupos = <List<Desafio>>[];
    for (final d in lista) {
      if (usados.contains(d.id)) continue;
      final original = porId[d.revanchaDe];
      if (original != null && !usados.contains(original.id)) {
        grupos.add([d, original]);
        usados.addAll([d.id, original.id]);
      } else {
        grupos.add([d]);
        usados.add(d.id);
      }
    }
    return grupos;
  }
}

/// Un desafío y su revancha, juntos, con el resultado de la serie.
class _Serie extends StatelessWidget {
  const _Serie({
    required this.revancha,
    required this.original,
    required this.fila,
  });

  final Desafio revancha;
  final Desafio original;
  final Widget Function(Desafio d, {String? etiqueta}) fila;

  /// «Serie con Caro: 1 a 1» o «Revancha con Caro en juego».
  String get _titulo {
    final nombre = revancha.otroNombre;
    if (!revancha.terminado || !original.terminado) {
      return Interfaz.f(
        'desafio.desafios_panel.revancha_con_en_juego',
        'Revancha con {1} en juego',
        [nombre],
      );
    }
    int cuenta(String r) =>
        [revancha, original].where((d) => d.resultado == r).length;
    return Interfaz.f(
      'desafio.desafios_panel.serie_con_a',
      'Serie con {1}: {2} a {3}',
      [nombre, cuenta('gane'), cuenta('perdi')],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
          child: TextoUnaLinea(
            _titulo,
            estilo: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: TextoFondo.fuerte(context),
            ),
          ),
        ),
        fila(
          revancha,
          etiqueta: Interfaz.t('desafio.desafios_panel.revancha', 'Revancha'),
        ),
        fila(
          original,
          etiqueta: Interfaz.t('desafio.desafios_panel.desafio', 'Desafío'),
        ),
      ],
    );
  }
}

/// Una fila de desafío (se usa también en el historial).
class FilaDesafio extends StatelessWidget {
  const FilaDesafio({
    super.key,
    required this.d,
    this.etiqueta,
    required this.guardada,
    required this.onJugar,
    required this.onRechazar,
    required this.onVer,
  });

  final Desafio d;

  /// «Revancha» o «Desafío» cuando va dentro de una serie.
  final String? etiqueta;

  /// Es la copia guardada: sin conexión no se puede jugar ni rechazar.
  final bool guardada;
  final VoidCallback onJugar;
  final VoidCallback onRechazar;
  final VoidCallback onVer;

  /// Una sola línea (si no entra, se achica).
  String get _texto {
    if (d.meToca) {
      return d.soyRetador
          ? Interfaz.t(
              'desafio.desafios_panel.tu_turno_quedo_sin_terminar',
              'Tu turno quedó sin terminar',
            )
          : Interfaz.f('desafio.desafios_panel.te_desafio', '{1} te desafió', [
              d.otroNombre,
            ]);
    }
    return switch (d.estado) {
      'esperando' || 'rival' => Interfaz.f(
        'desafio.desafios_panel.esperando_a',
        'Esperando a {1}',
        [d.otroNombre],
      ),
      'rechazado' =>
        d.soyRetador
            ? Interfaz.f('desafio.desafios_panel.no_acepto', '{1} no aceptó', [
                d.otroNombre,
              ])
            : Interfaz.f(
                'desafio.desafios_panel.rechazaste_a',
                'Rechazaste a {1}',
                [d.otroNombre],
              ),
      'vencido' => Interfaz.t(
        'desafio.desafios_panel.vencio_sin_jugarse',
        'Venció sin jugarse',
      ),
      _ => switch (d.resultado) {
        'gane' => Interfaz.f(
          'desafio.desafios_panel.le_ganaste_a',
          '¡Le ganaste a {1}!',
          [d.otroNombre],
        ),
        'perdi' => Interfaz.f('desafio.desafios_panel.gano', 'Ganó {1}', [
          d.otroNombre,
        ]),
        _ => Interfaz.f('desafio.desafios_panel.empate_con', 'Empate con {1}', [
          d.otroNombre,
        ]),
      },
    };
  }

  /// Juego y marcador cortos, en una línea: «La honda · 165 a 165» (en una
  /// serie, con «Revancha · » o «Desafío · » adelante).
  String get _detalle {
    final e = etiqueta;
    return e == null ? _juegoYMarcador : '$e · $_juegoYMarcador';
  }

  String get _juegoYMarcador {
    if (d.meToca && !d.soyRetador) {
      final vence = d.vence;
      if (vence == null) return d.juego.corto;
      final h = vence.difference(DateTime.now()).inMinutes / 60;
      return '${d.juego.corto} · ${h >= 1 ? 'vence en ${h.floor()} h' : 'vence en ${(h * 60).ceil().clamp(1, 59)} min'}';
    }
    if (d.terminado && (d.susAciertos != null || d.suMarca != null)) {
      return '${d.juego.corto} · ${d.marcadorCorto}';
    }
    return d.juego.corto;
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final verResultado = d.terminado && !d.cobrado;
    Widget? accion;
    if (!guardada && d.meToca) {
      accion = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _boton(
            'desafio.desafios_panel.jugar',
            Interfaz.t('desafio.desafios_panel.jugar', 'Jugar'),
            PlayfulColors.orange,
            onJugar,
          ),
          if (d.puedoRechazar) ...[
            const SizedBox(height: 6),
            _boton(
              'desafio.desafios_panel.rechazar',
              Interfaz.t('desafio.desafios_panel.rechazar_2', 'Rechazar'),
              PlayfulColors.red,
              onRechazar,
            ),
          ],
        ],
      );
    } else if (verResultado) {
      accion = _boton(
        'desafio.desafios_panel.ver',
        Interfaz.t('desafio.desafios_panel.ver', 'Ver'),
        PlayfulColors.green,
        onVer,
      );
    }
    // Toda la fila se toca para ver el resultado (cuando no me toca jugar).
    final verlo = !d.meToca && d.estado != 'anulado';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: BotonServidor(
        id: 'desafio.desafios_panel.toque_toque',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: verlo ? onVer : null,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: e.tarjeta(destacar: d.meToca || verResultado),
            child: Row(
              children: [
                PlayerAvatar(
                  characterId: d.otroPersonaje,
                  colorId: d.otroColor,
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _texto,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: e.texto,
                          ),
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _detalle,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (accion != null) ...[const SizedBox(width: 10), accion],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _boton(String id, String texto, Color color, VoidCallback onTap) =>
      SizedBox(
        width: 110,
        child: AppButton(
          id: id,
          label: texto,
          color: color,
          compact: true,
          onPressed: onTap,
        ),
      );
}
