import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_scope.dart';
import '../../core/app_state.dart';
import '../../core/errores/errores.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/servidor/mensajes_servidor.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import '../desafio/insignia.dart';
import 'cruce.dart';
import 'intercambios_datos.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Intercambios con amigos: lo que te ofrecen (para responder), lo que
/// ofreciste y los últimos hechos. Al cruzarse los objetos se ve la
/// animación con las caritas de los dos.
class IntercambiosScreen extends StatefulWidget {
  const IntercambiosScreen({super.key});

  @override
  State<IntercambiosScreen> createState() => _IntercambiosScreenState();
}

class _IntercambiosScreenState extends State<IntercambiosScreen> {
  Future<List<Intercambio>?>? _lista;
  int? _ocupado;

  IntercambiosDatos get _datos =>
      IntercambiosDatos(AppScope.of(context).client);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _lista ??= _cargar();
  }

  Future<List<Intercambio>?> _cargar() async {
    try {
      final l = await _datos.lista();
      unawaited(_festejarNuevos(l));
      return l;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'intercambios.cargar');
      return null;
    }
  }

  /// Los hechos que todavía no vio (por ejemplo, el otro aceptó mientras no
  /// estaba): la animación una vez por intercambio.
  Future<void> _festejarNuevos(List<Intercambio> l) async {
    final prefs = await SharedPreferences.getInstance();
    final vistos = prefs.getStringList('intercambios_vistos') ?? const [];
    final nuevos = [
      for (final t in l)
        if (t.estado == 'hecho' && !vistos.contains('${t.id}')) t,
    ];
    if (nuevos.isEmpty) return;
    await prefs.setStringList('intercambios_vistos', [
      ...vistos.skip(vistos.length > 80 ? vistos.length - 80 : 0),
      for (final t in nuevos) '${t.id}',
    ]);
    if (!mounted) return;
    unawaited(AppScope.of(context).claimAccessories());
    for (final t in nuevos) {
      if (!mounted) return;
      await mostrarCruce(context, t);
    }
  }

  Future<void> _hacer(
    Intercambio t,
    Future<Map<String, dynamic>> Function() llamada,
  ) async {
    setState(() => _ocupado = t.id);
    Map<String, dynamic> r;
    try {
      r = await llamada();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'intercambios.hacer');
      if (mounted) {
        setState(() => _ocupado = null);
        await mostrarAvisoConexion(context);
      }
      return;
    }
    if (!mounted) return;
    setState(() => _ocupado = null);
    if (r['ok'] != true) {
      await showGameDialog(
        context,
        title: Interfaz.t(
          'intercambios.intercambios_screen.no_se_pudo',
          'No se pudo',
        ),
        message: MensajesServidor.de(
          r['reason'] as String?,
          'Intenta de nuevo en un rato.',
        ),
      );
    }
    setState(() => _lista = _cargar());
  }

  /// Elegir qué dar a cambio: sus objetos de la misma sección; los que el
  /// otro ya tiene se marcan, pero se pueden ofrecer igual.
  Future<void> _contraofrecer(Intercambio t) async {
    List<ObjetoIntercambio> opciones;
    try {
      opciones = await _datos.opciones(t.id);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'intercambios.opciones');
      if (mounted) await mostrarAvisoConexion(context);
      return;
    }
    if (!mounted) return;
    if (opciones.isEmpty) {
      await showGameDialog(
        context,
        title: Interfaz.t(
          'intercambios.intercambios_screen.nada_para_ofrecer',
          'Nada para ofrecer',
        ),
        message: Interfaz.t(
          'intercambios.intercambios_screen.no_tienes_repetidos_de_este',
          'No tienes repetidos de este tipo para dar a cambio. Puedes rechazar la oferta o esperar a tener uno.',
        ),
      );
      return;
    }
    final o = await showModalBottomSheet<ObjetoIntercambio>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (final x in opciones)
              BotonServidor(
                id: 'intercambios.intercambios_screen.toque_ya_lo_tiene',
                child: GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(x),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F4EE),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Expanded(child: GameImage(x.imagen)),
                        Text(
                          x.loTiene ? 'Ya lo tiene' : x.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: x.loTiene
                                ? AppColors.textSecondary
                                : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (o == null || !mounted) return;
    if (o.loTiene) {
      final igual = await showGameDialog(
        context,
        title: '${t.de.nombre} ya tiene ${o.nombre}',
        message: Interfaz.t(
          'intercambios.intercambios_screen.quieres_ofrecerselo_igual',
          '¿Quieres ofrecérselo igual?',
        ),
        confirmLabel: Interfaz.t(
          'intercambios.intercambios_screen.ofrecer_igual',
          'Ofrecer igual',
        ),
        cancelLabel: Interfaz.t('intercambios.intercambios_screen.no', 'No'),
      );
      if (!igual || !mounted) return;
    }
    await _hacer(
      t,
      () => _datos.responder(t.id, 'contraofrecer', objeto: o.id),
    );
  }

  /// Aceptar lo que cierra el intercambio: si se hizo, la animación.
  Future<void> _aceptar(Intercambio t) async {
    await _hacer(t, () async {
      final r = t.soyQuienOfrece
          ? await _datos.decidir(t.id, aceptar: true)
          : await _datos.responder(t.id, 'aceptar');
      if (r['estado'] == 'hecho' && mounted) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList('intercambios_vistos', [
          ...?prefs.getStringList('intercambios_vistos'),
          '${t.id}',
        ]);
        if (!mounted) return r;
        unawaited(AppScope.of(context).claimAccessories());
        await mostrarCruce(context, t);
      }
      return r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    return AyudaAlEntrar(
      clave: 'intercambios',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t(
                    'intercambios.intercambios_screen.intercambios',
                    'Intercambios',
                  ),
                  showHome: false,
                ),
                Expanded(
                  child: FutureBuilder<List<Intercambio>?>(
                    future: _lista,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final l = snap.data;
                      if (l == null || l.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              l == null
                                  ? 'Los intercambios necesitan conexión.'
                                  : 'Todavía no hay intercambios. En el '
                                        'armario, mantén presionado un objeto '
                                        'repetido para ofrecérselo a un amigo.',
                              textAlign: TextAlign.center,
                              style: e.suave.copyWith(
                                color: TextoFondo.suave(context),
                              ),
                            ),
                          ),
                        );
                      }
                      final toca = l.where((t) => t.meToca).toList();
                      final espera = l
                          .where((t) => t.abierto && !t.meToca)
                          .toList();
                      final fin = l.where((t) => !t.abierto).toList();
                      return RefreshIndicator(
                        onRefresh: () async {
                          setState(() => _lista = _cargar());
                          await _lista;
                        },
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            for (final (titulo, grupo) in [
                              ('Te toca responder', toca),
                              ('Esperando respuesta', espera),
                              ('Últimos', fin),
                            ])
                              if (grupo.isNotEmpty) ...[
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    4,
                                    8,
                                    4,
                                    6,
                                  ),
                                  child: Text(
                                    titulo,
                                    style: e.nombre.copyWith(
                                      color: TextoFondo.fuerte(context),
                                    ),
                                  ),
                                ),
                                for (final t in grupo)
                                  _Tarjeta(
                                    t: t,
                                    ocupado: _ocupado == t.id,
                                    onAceptar: () => _aceptar(t),
                                    onContraofrecer: () => _contraofrecer(t),
                                    onNo: () => _hacer(
                                      t,
                                      () => t.soyQuienOfrece
                                          ? _datos.decidir(t.id, aceptar: false)
                                          : _datos.responder(t.id, 'rechazar'),
                                    ),
                                    onVer: () => mostrarCruce(context, t),
                                  ),
                              ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.t,
    required this.ocupado,
    required this.onAceptar,
    required this.onContraofrecer,
    required this.onNo,
    required this.onVer,
  });

  final Intercambio t;
  final bool ocupado;
  final VoidCallback onAceptar;
  final VoidCallback onContraofrecer;
  final VoidCallback onNo;
  final VoidCallback onVer;

  String get _texto {
    final o = t.otro.nombre;
    return switch (t.estado) {
      'ofrecido' when t.soyQuienOfrece && t.regalo =>
        'Le regalas ${t.ofrece.nombre} a $o.',
      'ofrecido' when t.soyQuienOfrece =>
        'Le ofreciste ${t.ofrece.nombre} a $o.',
      'ofrecido' when t.regalo => '¡$o te quiere regalar ${t.ofrece.nombre}!',
      'ofrecido' => '$o te ofrece ${t.ofrece.nombre}. ¿Qué le das a cambio?',
      'contraoferta' when t.soyQuienOfrece =>
        '$o te da ${t.pide?.nombre} a cambio de ${t.ofrece.nombre}.',
      'contraoferta' =>
        'Le ofreciste ${t.pide?.nombre} a $o por ${t.ofrece.nombre}.',
      'hecho' => '¡Intercambio hecho con $o!',
      'rechazado' => 'No se hizo el intercambio con $o.',
      'cancelado' => 'Se canceló la oferta.',
      'vencido' => 'Se venció la oferta con $o.',
      _ => 'Uno de los dos ya no tenía el objeto: nadie perdió nada.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final botones = <Widget>[
      if (t.meToca && t.estado == 'ofrecido' && t.regalo) ...[
        BotonServidor(
          id: 'intercambios.intercambios_screen.no_gracias',
          child: TextButton(
            onPressed: onNo,
            child: Text(
              Interfaz.t(
                'intercambios.intercambios_screen.no_gracias_2',
                'No, gracias',
              ),
            ),
          ),
        ),
        BotonServidor(
          id: 'intercambios.intercambios_screen.aceptar',
          child: FilledButton(
            onPressed: onAceptar,
            child: Text(
              Interfaz.t(
                'intercambios.intercambios_screen.aceptar_3',
                'Aceptar',
              ),
            ),
          ),
        ),
      ] else if (t.meToca && t.estado == 'ofrecido') ...[
        BotonServidor(
          id: 'intercambios.intercambios_screen.rechazar',
          child: TextButton(
            onPressed: onNo,
            child: Text(
              Interfaz.t(
                'intercambios.intercambios_screen.rechazar_3',
                'Rechazar',
              ),
            ),
          ),
        ),
        BotonServidor(
          id: 'intercambios.intercambios_screen.ofrecer_algo',
          child: FilledButton(
            onPressed: onContraofrecer,
            child: Text(
              Interfaz.t(
                'intercambios.intercambios_screen.ofrecer_algo_2',
                'Ofrecer algo',
              ),
            ),
          ),
        ),
      ] else if (t.meToca) ...[
        BotonServidor(
          id: 'intercambios.intercambios_screen.rechazar_2',
          child: TextButton(
            onPressed: onNo,
            child: Text(
              Interfaz.t(
                'intercambios.intercambios_screen.rechazar_4',
                'Rechazar',
              ),
            ),
          ),
        ),
        BotonServidor(
          id: 'intercambios.intercambios_screen.aceptar_2',
          child: FilledButton(
            onPressed: onAceptar,
            child: Text(
              Interfaz.t(
                'intercambios.intercambios_screen.aceptar_4',
                'Aceptar',
              ),
            ),
          ),
        ),
      ] else if (t.abierto && t.soyQuienOfrece && t.estado == 'ofrecido')
        BotonServidor(
          id: 'intercambios.intercambios_screen.cancelar',
          child: TextButton(
            onPressed: onNo,
            child: Text(
              Interfaz.t(
                'intercambios.intercambios_screen.cancelar_2',
                'Cancelar',
              ),
            ),
          ),
        )
      else if (t.estado == 'hecho')
        BotonServidor(
          id: 'intercambios.intercambios_screen.ver',
          child: TextButton(
            onPressed: onVer,
            child: Text(
              Interfaz.t('intercambios.intercambios_screen.ver_2', 'Ver'),
            ),
          ),
        ),
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: e.tarjeta(destacar: t.meToca),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PlayerAvatar(
                characterId: t.otro.personaje,
                colorId: t.otro.color,
                size: 44,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(_texto, style: e.suave)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: GameImage(t.ofrece.imagen),
              ),
              if (t.pide case final p?) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Icon(Icons.swap_horiz_rounded, size: 30),
                ),
                SizedBox(width: 64, height: 64, child: GameImage(p.imagen)),
              ],
            ],
          ),
          if (botones.isNotEmpty)
            ocupado
                ? const Padding(
                    padding: EdgeInsets.all(8),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: botones,
                  ),
        ],
      ),
    );
  }
}
