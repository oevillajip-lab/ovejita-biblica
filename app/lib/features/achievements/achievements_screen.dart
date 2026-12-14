import '../../core/guias/ayuda_al_entrar.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/app_scope.dart';
import '../../core/destinos/destinos.dart';
import '../../core/novedades/marca_nuevo.dart';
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
import '../../core/ui/icono_juego.dart';

part 'partes/piezas.dart';
part 'widgets/camino.dart';
part 'widgets/lista.dart';

/// "Mis logros". Todo viene del servidor: la lista, lo que lleva cada uno y
/// los que ganó (función logros_estado), y cómo se muestra («pantalla» en
/// logros.json: camino, lista o grilla; los ganados juntos o en su lugar;
/// el orden; a dónde lleva «¡A jugar!»).
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key, this.abrir = const []});

  /// Las medallas a las que lleva un aviso (ids): se abre en su grupo, se
  /// baja hasta la primera y quedan marcadas como nuevas.
  final List<String> abrir;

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
                        abrir: widget.abrir,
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
    required this.abrir,
    required this.estado,
    required this.pantalla,
    required this.balance,
    required this.currency,
    required this.levelName,
    required this.stepsName,
    required this.level,
  });

  final List<String> abrir;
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

  /// El grupo elegido en la fila de botones (null: el de un logro recién
  /// ganado; si no, el que tenga algo pendiente, o el último si ya logró
  /// todo).
  String? _grupo;

  /// Qué logros del grupo se ven: todos, los que faltan o los ganados.
  String _filtro = 'todos';

  @override
  void initState() {
    super.initState();
    if (!widget.pantalla.bajar && widget.abrir.isEmpty) return;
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
    final grupos = widget.estado.gruposVisibles(pantalla);
    final todos = [for (final (_, l) in grupos) ...l];
    final done = todos.where((l) => l.ganado).length;
    final mejorRacha = todos
        .where((l) => l.cuenta == 'racha' || l.id.startsWith('racha'))
        .fold<int>(0, (m, l) => l.valor > m ? l.valor : m);
    // La medalla a la que lleva el aviso (si está entre las que se ven).
    final foco = widget.abrir
        .where((id) => todos.any((l) => l.id == id))
        .firstOrNull;
    if (!grupos.any((g) => g.$1.id == _grupo)) {
      // La del aviso, o las recién ganadas: se abre en su grupo.
      final nuevos = widget.estado.nuevos;
      final conFoco = foco == null
          ? null
          : grupos.where((g) => g.$2.any((l) => l.id == foco)).firstOrNull;
      final conNuevo = grupos
          .where((g) => g.$2.any((l) => nuevos.contains(l.id)))
          .firstOrNull;
      final conPendiente = grupos
          .where((g) => g.$2.any((l) => !l.ganado))
          .firstOrNull;
      _grupo =
          (conFoco ?? conNuevo ?? conPendiente ?? grupos.lastOrNull)?.$1.id;
    }
    final elegido = grupos.where((g) => g.$1.id == _grupo).firstOrNull;
    final suyos = elegido?.$2 ?? const <Logro>[];
    var faltan = suyos.where((l) => !l.ganado).toList();
    if (pantalla.orden == 'cerca_primero') {
      faltan = [...faltan]..sort((a, b) => b.avance.compareTo(a.avance));
    }
    final ganados = suyos.where((l) => l.ganado).toList();
    final filtrados = switch (_filtro) {
      'hechos' => ganados,
      'por_hacer' => faltan,
      _ => suyos,
    };
    final actual = faltan.firstOrNull;
    final datos = _DatosLogro(
      pantalla: pantalla,
      playful: playful,
      currency: widget.currency,
      nuevos: [...widget.estado.nuevos, ...widget.abrir],
      actual: foco ?? actual?.id,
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
          const SizedBox(height: 12),
          // Un botón por grupo, en una fila que se desliza.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                for (final (g, l) in grupos)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: _BotonGrupo(
                      grupo: g,
                      ganados: l.where((x) => x.ganado).length,
                      total: l.length,
                      elegido: g.id == _grupo,
                      playful: playful,
                      onTocar: () => setState(() => _grupo = g.id),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final (id, nombre) in [
                (
                  'todos',
                  Interfaz.t('achievements.achievements_screen.todos', 'Todos'),
                ),
                (
                  'por_hacer',
                  Interfaz.t(
                    'achievements.achievements_screen.por_hacer',
                    'Por hacer',
                  ),
                ),
                (
                  'hechos',
                  Interfaz.t(
                    'achievements.achievements_screen.hechos',
                    'Hechos',
                  ),
                ),
              ])
                ChoiceChip(
                  label: Text(nombre),
                  selected: _filtro == id,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _filtro == id ? Colors.white : AppColors.textPrimary,
                  ),
                  selectedColor: playful
                      ? PlayfulColors.purple
                      : AppColors.gold,
                  backgroundColor: Colors.white,
                  onSelected: (_) => setState(() => _filtro = id),
                ),
            ],
          ),
          if (elegido != null) ...[
            const SizedBox(height: 12),
            SceneText(
              '${elegido.$1.nombre} · ${ganados.length}/${suyos.length}',
              fontSize: 18,
            ),
            const SizedBox(height: 6),
            _contenido(elegido.$1, filtrados, datos),
          ],
        ],
      ),
    );
  }

  /// Los logros del grupo elegido, según el filtro: los ganados en su
  /// vitrina y los demás como pida la pantalla (camino, lista o grilla).
  Widget _contenido(LogroGrupo grupo, List<Logro> logros, _DatosLogro datos) {
    if (logros.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: SceneText(
          _filtro == 'hechos'
              ? Interfaz.t(
                  'achievements.achievements_screen.todavia_ninguno',
                  'Todavía ninguno. ¡Tú puedes!',
                )
              : Interfaz.t(
                  'achievements.achievements_screen.completo',
                  '¡Completaste todo este grupo!',
                ),
          fontSize: 16,
        ),
      );
    }
    if (_filtro == 'hechos') {
      return _Vitrina(
        ganados: [for (final l in logros) (grupo, l)],
        datos: datos,
      );
    }
    return switch (widget.pantalla.vista) {
      'lista' => _Lista(logros: logros, grupo: grupo, datos: datos),
      'grilla' => _Grilla(logros: logros, grupo: grupo, datos: datos),
      _ => _Camino(logros: logros, grupo: grupo, datos: datos),
    };
  }
}
