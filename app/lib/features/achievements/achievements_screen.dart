import '../../core/guias/ayuda_al_entrar.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/offline/copia_local.dart';
import '../../core/progress/player_level.dart';
import '../../core/resources/recursos.dart';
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

/// "Mis logros": un camino de medallas por grupos (Aventura, Preguntas…).
/// Todo viene del servidor: la lista, lo que lleva y los que ganó.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  /// Los logros y si son la copia guardada (null: nunca se pudieron traer).
  Future<(LogrosEstado, bool)?>? _estado;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _estado ??= _load();
  }

  /// Del servidor (que de paso da los logros ya alcanzados) o, sin
  /// conexión, la última copia guardada.
  Future<(LogrosEstado, bool)?> _load() async {
    final state = AppScope.of(context);
    if (state.auth.currentUser == null) return (const LogrosEstado(), false);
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
              ? '¡Ganaste un logro nuevo!'
              : '¡Ganaste ${estado.nuevos.length} logros nuevos!',
        );
      }
    }
    return (estado, copia.guardada);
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
                  child: FutureBuilder<(LogrosEstado, bool)?>(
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
                      final (estado, guardada) = data;
                      final path = _Path(
                        estado: estado,
                        balance: state.talentos,
                        currency: state.config.economy.coins,
                        levelName: state.levelName,
                        stepsName: state.config.economy.steps,
                        level: state.level,
                      );
                      if (!guardada) return path;
                      return Column(
                        children: [
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                            child: CopiaGuardadaAviso(),
                          ),
                          Expanded(child: path),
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

class _Path extends StatefulWidget {
  const _Path({
    required this.estado,
    required this.balance,
    required this.currency,
    required this.levelName,
    required this.stepsName,
    required this.level,
  });

  final LogrosEstado estado;
  final PlayerLevel level;
  final int balance;
  final String currency;
  final String levelName;
  final String stepsName;

  @override
  State<_Path> createState() => _PathState();
}

class _PathState extends State<_Path> {
  final _target = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Al entrar se ve el principio y después baja solo hasta el logro
    // en el que va el jugador.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 700), () {
        if (!mounted) return;
        final ctx = _target.currentContext;
        if (ctx == null || !ctx.mounted) return;
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.5,
          duration: const Duration(milliseconds: 1800),
          curve: Curves.easeInOutCubic,
        );
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final level = widget.level;
    final playful = AppStyleData.of(context).isPlayful;
    final grupos = widget.estado.porGrupo();
    final todos = [for (final (_, l) in grupos) ...l];
    final done = todos.where((l) => l.ganado).length;
    final mejorRacha = todos
        .where((l) => l.id.startsWith('racha'))
        .fold<int>(0, (m, l) => l.valor > m ? l.valor : m);
    // Primer logro que falta (o el último si ya están todos).
    var current = todos.indexWhere((l) => !l.ganado);
    if (current < 0) current = todos.length - 1;
    // Todo construido de una vez para poder bajar hasta el logro actual.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Summary(
            items: [
              ('${level.level}', widget.levelName),
              ('${level.steps}', widget.stepsName),
              ('${widget.balance}', widget.currency),
              ('$mejorRacha', 'Mejor racha'),
            ],
            playful: playful,
          ),
          const SizedBox(height: 10),
          SceneText('$done de ${todos.length} logros', fontSize: 20),
          for (final (grupo, logros) in grupos) ...[
            const SizedBox(height: 14),
            SceneText(
              '${grupo.nombre} · ${logros.where((l) => l.ganado).length}/${logros.length}',
              fontSize: 18,
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < logros.length; i++)
              _Node(
                key: todos.indexOf(logros[i]) == current ? _target : null,
                logro: logros[i],
                medallaGrupo: grupo.medalla,
                nuevo: widget.estado.nuevos.contains(logros[i].id),
                // Zigzag: izquierda, centro, derecha, centro...
                align: const [-0.6, 0.0, 0.6, 0.0][i % 4],
                nextAlign: i + 1 < logros.length
                    ? const [-0.6, 0.0, 0.6, 0.0][(i + 1) % 4]
                    : null,
                playful: playful,
                currency: widget.currency,
              ),
          ],
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.items, required this.playful});

  final List<(String, String)> items;
  final bool playful;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: playful ? PlayfulColors.outline : AppColors.goldSoft,
        width: playful ? 3 : 1,
      ),
    ),
    child: Row(
      children: [
        for (final (value, label) in items)
          Expanded(
            child: Column(
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: AppColors.gold,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _Node extends StatelessWidget {
  const _Node({
    super.key,
    required this.logro,
    required this.medallaGrupo,
    required this.nuevo,
    required this.align,
    required this.nextAlign,
    required this.playful,
    required this.currency,
  });

  final Logro logro;
  final String medallaGrupo;
  final bool nuevo;
  final double align;
  final double? nextAlign;
  final bool playful;
  final String currency;

  /// Tocar la medalla explica qué hay que hacer y qué se gana.
  void _explicar(BuildContext context) {
    unawaited(_mostrar(context));
  }

  Future<void> _mostrar(BuildContext context) async {
    final lleva = logro.valor.clamp(0, logro.meta);
    await showGameDialog(
      context,
      title: logro.nombre,
      message: [
        if (logro.texto.isNotEmpty) logro.texto,
        logro.ganado ? '¡Ya lo ganaste!' : 'Llevas $lleva de ${logro.meta}.',
        if (logro.premio > 0) 'Premio: ${logro.premio} $currency.',
      ].join('\n'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reached = logro.ganado;
    const size = 78.0;
    final outline = playful ? PlayfulColors.outline : AppColors.gold;
    final medalla = logro.medalla ?? medallaGrupo;
    // Sin imagen (todavía no se subió la medalla): estrella de siempre.
    Widget estrella() => Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: reached
            ? (playful ? PlayfulColors.yellow : Colors.white)
            : const Color(0xFFE9E6E0),
        border: Border.all(
          color: reached ? outline : const Color(0xFFBDB8AF),
          width: playful ? 3 : 1.4,
        ),
      ),
      child: Icon(
        reached ? Icons.star_rounded : Icons.lock_outline_rounded,
        size: size * 0.55,
        color: reached
            ? (playful ? Colors.white : AppColors.gold)
            : const Color(0xFF9E998F),
      ),
    );
    Widget imagen = Image(
      image: Recursos.instance.imagen(medalla),
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => estrella(),
    );
    // Las que faltan se ven grises.
    if (!reached) {
      imagen = Opacity(
        opacity: 0.55,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            0.33, 0.33, 0.33, 0, 0, //
            0.33, 0.33, 0.33, 0, 0, //
            0.33, 0.33, 0.33, 0, 0, //
            0, 0, 0, 1, 0,
          ]),
          child: imagen,
        ),
      );
    }
    return SizedBox(
      height: 140,
      child: CustomPaint(
        painter: _Trail(
          from: align,
          to: nextAlign,
          color: playful ? Colors.white : AppColors.goldSoft,
        ),
        child: Align(
          alignment: Alignment(align, -1),
          child: BotonServidor(
            id: 'achievements.achievements_screen.toque_achievements_achievements_sc',
            child: GestureDetector(
              onTap: () => _explicar(context),
              behavior: HitTestBehavior.opaque,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      SizedBox(width: size, height: size, child: imagen),
                      if (nuevo)
                        Positioned(
                          right: -8,
                          top: -6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: PlayfulColors.orange,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              Interfaz.t(
                                'achievements.achievements_screen.nuevo',
                                '¡Nuevo!',
                              ),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Container(
                    constraints: const BoxConstraints(maxWidth: 220),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: TextoUnaLinea(
                      reached
                          ? logro.nombre
                          : '${logro.nombre} · ${logro.valor.clamp(0, logro.meta)}/${logro.meta}',
                      estilo: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: reached
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Línea punteada que une un logro con el siguiente.
class _Trail extends CustomPainter {
  _Trail({required this.from, required this.to, required this.color});

  final double from;
  final double? to;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (to == null) return;
    double x(double a) => size.width / 2 + a * size.width / 2 * 0.75;
    final start = Offset(x(from), 40);
    final end = Offset(x(to!), size.height + 40);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    const dots = 7;
    for (var i = 1; i < dots; i++) {
      final t = i / dots;
      canvas.drawCircle(Offset.lerp(start, end, t)!, 4, paint);
    }
  }

  @override
  bool shouldRepaint(_Trail old) =>
      old.from != from || old.to != to || old.color != color;
}
