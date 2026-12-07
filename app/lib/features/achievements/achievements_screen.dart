import '../../core/guias/ayuda_al_entrar.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/navegacion/ir_a.dart';
import '../../core/offline/copia_local.dart';
import '../../core/progress/player_level.dart';
import '../../core/resources/recursos.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/diseno.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/scene_text.dart';
import 'logros_datos.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/boton_servidor.dart';

part 'partes/piezas.dart';
part 'widgets/camino.dart';
part 'widgets/lista.dart';

/// "Mis logros". Todo viene del servidor: la lista, lo que lleva cada uno y
/// los que ganó (función logros_estado), y cómo se muestra («pantalla» en
/// logros.json: camino, lista o grilla; los ganados juntos o en su lugar;
/// el orden; a dónde lleva «¡A jugar!»).
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  /// Los logros, si son la copia guardada y cómo se muestran (null: nunca
  /// se pudieron traer).
  Future<(LogrosEstado, bool, LogrosPantalla)?>? _estado;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _estado ??= _load();
  }

  /// Del servidor (que de paso da los logros ya alcanzados) o, sin
  /// conexión, la última copia guardada.
  Future<(LogrosEstado, bool, LogrosPantalla)?> _load() async {
    final state = AppScope.of(context);
    final pantalla = LogrosPantalla.cargar();
    if (state.auth.currentUser == null) {
      return (const LogrosEstado(), false, await pantalla);
    }
    final copia = await CopiaLocal.traer(
      state,
      'logros_servidor',
      () => state.client.rpc<dynamic>('logros_estado'),
    );
    if (copia == null) return null;
    final estado = LogrosEstado.fromJson(copia.datos);
    if (!copia.guardada && estado.nuevos.isNotEmpty) {
      // Los premios ya los pagó el servidor: se muestra el saldo nuevo.
      unawaited(state.loadMapProgress());
      if (mounted) {
        showGameToast(
          context,
          estado.nuevos.length == 1
              ? Interfaz.t(
                  'achievements.achievements_screen.ganaste_uno',
                  '¡Ganaste un logro nuevo!',
                )
              : '${Interfaz.t('achievements.achievements_screen.ganaste_varios', '¡Ganaste logros nuevos!')} (${estado.nuevos.length})',
        );
      }
    }
    return (estado, copia.guardada, await pantalla);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return AyudaAlEntrar(
      clave: 'logros',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t(
                    'achievements.achievements_screen.mis_logros',
                    'Mis logros',
                  ),
                  showHome: false,
                ),
                Expanded(
                  child: FutureBuilder<(LogrosEstado, bool, LogrosPantalla)?>(
                    future: _estado,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final data = snap.data;
                      if (data == null) {
                        return SinCopiaAviso(
                          texto: Interfaz.t(
                            'achievements.achievements_screen.tus_logros_se_descargan_la_p',
                            'Tus logros se descargan la primera vez que entras con conexión. Vuelve cuando tengas internet.',
                          ),
                        );
                      }
                      final (estado, guardada, pantalla) = data;
                      final logros = _Logros(
                        estado: estado,
                        pantalla: pantalla,
                        balance: state.talentos,
                        currency: state.config.economy.coins,
                        levelName: state.levelName,
                        stepsName: state.config.economy.steps,
                        level: state.level,
                      );
                      if (!guardada) return logros;
                      return Column(
                        children: [
                          Padding(
                            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                            child: CopiaGuardadaAviso(),
                          ),
                          Expanded(child: logros),
                        ],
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

/// Todo lo de la pantalla, como lo pide [pantalla].
class _Logros extends StatefulWidget {
  const _Logros({
    required this.estado,
    required this.pantalla,
    required this.balance,
    required this.currency,
    required this.levelName,
    required this.stepsName,
    required this.level,
  });

  final LogrosEstado estado;
  final LogrosPantalla pantalla;
  final PlayerLevel level;
  final int balance;
  final String currency;
  final String levelName;
  final String stepsName;

  @override
  State<_Logros> createState() => _LogrosState();
}

class _LogrosState extends State<_Logros> {
  final _target = GlobalKey();

  /// Grupos abiertos. Con 33 mundos, mostrarlos todos a la vez es un scroll
  /// que no termina nunca.
  final _abiertas = <String>{};
  bool _abriPrimera = false;

  @override
  void initState() {
    super.initState();
    if (!widget.pantalla.bajar) return;
    // Al entrar se ve el principio y después baja solo hasta el primer
    // logro que falta.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 700), () {
        if (!mounted) return;
        final ctx = _target.currentContext;
        if (ctx == null || !ctx.mounted) return;
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.35,
          duration: const Duration(milliseconds: 1600),
          curve: Curves.easeInOutCubic,
        );
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final pantalla = widget.pantalla;
    final playful = AppStyleData.of(context).isPlayful;
    final vista = widget.estado.vista(pantalla);
    final todos = [
      for (final (_, l) in widget.estado.porGrupo())
        ...l.where((x) => !x.oculto),
    ];
    final done = todos.where((l) => l.ganado).length;
    final mejorRacha = todos
        .where((l) => l.cuenta == 'racha' || l.id.startsWith('racha'))
        .fold<int>(0, (m, l) => l.valor > m ? l.valor : m);
    // El primer logro que falta, en el orden de la pantalla.
    final enGrupos = vista.enGrupos;
    final actual = enGrupos.where((l) => !l.ganado).firstOrNull;
    if (!_abriPrimera) {
      // Al entrar queda abierto el grupo en el que está el jugador: el
      // primero con algo pendiente, o el último si ya logró todo.
      _abriPrimera = true;
      final conPendiente = vista.secciones
          .where((s) => s.$2.any((l) => !l.ganado))
          .firstOrNull;
      final cual = conPendiente ?? vista.secciones.lastOrNull;
      if (cual != null) _abiertas.add(cual.$1.id);
    }
    final datos = _DatosLogro(
      pantalla: pantalla,
      playful: playful,
      currency: widget.currency,
      nuevos: widget.estado.nuevos,
      actual: actual?.id,
      llave: _target,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pantalla.resumen) ...[
            _Summary(
              items: [
                ('${widget.level.level}', widget.levelName),
                ('${widget.level.steps}', widget.stepsName),
                ('${widget.balance}', widget.currency),
                (
                  '$mejorRacha',
                  Interfaz.t(
                    'achievements.achievements_screen.mejor_racha',
                    'Mejor racha',
                  ),
                ),
              ],
              playful: playful,
            ),
            const SizedBox(height: 10),
          ],
          SceneText(
            '$done / ${todos.length} ${Interfaz.t('achievements.achievements_screen.logros', 'logros')}',
            fontSize: 20,
          ),
          if (vista.vitrina.isNotEmpty) ...[
            const SizedBox(height: 14),
            _Vitrina(ganados: vista.vitrina, datos: datos),
          ],
          for (final (grupo, logros) in vista.secciones) ...[
            const SizedBox(height: 14),
            _Seccion(
              grupo: grupo,
              logros: logros,
              // Plegada, salvo la primera que tenga algo pendiente: esa es
              // en la que está el jugador ahora.
              abierta: !pantalla.plegado || _abiertas.contains(grupo.id),
              plegable: pantalla.plegado,
              onTocar: () => setState(() {
                if (!_abiertas.remove(grupo.id)) _abiertas.add(grupo.id);
              }),
              hijo: switch (pantalla.vista) {
                'lista' => _Lista(logros: logros, grupo: grupo, datos: datos),
                'grilla' => _Grilla(logros: logros, grupo: grupo, datos: datos),
                _ => _Camino(logros: logros, grupo: grupo, datos: datos),
              },
            ),
          ],
        ],
      ),
    );
  }
}
