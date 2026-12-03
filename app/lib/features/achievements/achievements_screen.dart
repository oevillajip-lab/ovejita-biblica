import '../../core/guias/ayuda_al_entrar.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/offline/copia_local.dart';
import '../../core/progress/player_level.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/scene_text.dart';

/// Un logro del camino. Solo se muestra: los premios (Pasos) los da siempre
/// el servidor, nunca esta pantalla.
class Achievement {
  const Achievement(this.title, this.goal, this.kind, {this.medal = false});

  final String title;
  final int goal;
  final AchievementKind kind;

  /// Medalla (hito grande) en vez de estrella.
  final bool medal;
}

enum AchievementKind { correct, streak, steps }

/// Lista de logros, en el orden del camino.
const achievements = [
  Achievement('Primera respuesta correcta', 1, AchievementKind.correct),
  Achievement('3 seguidas', 3, AchievementKind.streak),
  Achievement('10 correctas', 10, AchievementKind.correct),
  Achievement('100 Pasos ganados', 100, AchievementKind.steps, medal: true),
  Achievement('5 seguidas', 5, AchievementKind.streak),
  Achievement('25 correctas', 25, AchievementKind.correct),
  Achievement('500 Pasos ganados', 500, AchievementKind.steps, medal: true),
  Achievement('10 seguidas', 10, AchievementKind.streak),
  Achievement('50 correctas', 50, AchievementKind.correct),
  Achievement('100 correctas', 100, AchievementKind.correct, medal: true),
  Achievement('1000 Pasos ganados', 1000, AchievementKind.steps, medal: true),
];

class TriviaStats {
  const TriviaStats({
    this.answered = 0,
    this.correct = 0,
    this.bestStreak = 0,
    this.stepsTotal = 0,
  });

  final int answered;
  final int correct;
  final int bestStreak;
  final int stepsTotal;

  int valueFor(AchievementKind kind) => switch (kind) {
    AchievementKind.correct => correct,
    AchievementKind.streak => bestStreak,
    AchievementKind.steps => stepsTotal,
  };

  factory TriviaStats.fromJson(Map<String, dynamic>? json) => json == null
      ? const TriviaStats()
      : TriviaStats(
          answered: (json['answered'] as num?)?.toInt() ?? 0,
          correct: (json['correct'] as num?)?.toInt() ?? 0,
          bestStreak: (json['best_streak'] as num?)?.toInt() ?? 0,
          stepsTotal: (json['steps_earned_total'] as num?)?.toInt() ?? 0,
        );
}

/// "Mis logros": un camino serpenteante de estrellas y medallas.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  /// Los logros y si son la copia guardada (null: nunca se pudieron traer).
  Future<(TriviaStats, bool)?>? _stats;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stats ??= _load();
  }

  /// Del servidor o, sin conexión, la última copia guardada.
  Future<(TriviaStats, bool)?> _load() async {
    final state = AppScope.of(context);
    final user = state.auth.currentUser;
    if (user == null) return (const TriviaStats(), false);
    final copia = await CopiaLocal.traer(
      state,
      'logros',
      () => state.client
          .from('trivia_stats')
          .select('answered, correct, best_streak, steps_earned_total')
          .eq('user_id', user.id)
          // Una fila por partida (niños o mayores): la actual.
          .eq('slot', state.ageGroup.saveSlot)
          .maybeSingle(),
    );
    if (copia == null) return null;
    final datos = copia.datos;
    final stats = TriviaStats.fromJson(
      datos is Map ? Map<String, dynamic>.from(datos) : null,
    );
    // Los logros de Pasos cuentan todos los Pasos (trivia y misiones).
    return (
      TriviaStats(
        answered: stats.answered,
        correct: stats.correct,
        bestStreak: stats.bestStreak,
        stepsTotal: state.steps,
      ),
      copia.guardada,
    );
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
                const GameTopBar(title: 'Mis logros', showHome: false),
                Expanded(
                  child: FutureBuilder<(TriviaStats, bool)?>(
                    future: _stats,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final data = snap.data;
                      if (data == null) {
                        return const SinCopiaAviso(
                          texto:
                              'Tus logros se descargan la primera vez que '
                              'entras con conexión. Vuelve cuando tengas '
                              'internet.',
                        );
                      }
                      final (stats, guardada) = data;
                      final path = _Path(
                        stats: stats,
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
    required this.stats,
    required this.balance,
    required this.currency,
    required this.levelName,
    required this.stepsName,
    required this.level,
  });

  final TriviaStats stats;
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

  TriviaStats get stats => widget.stats;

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
    final done = achievements
        .where((a) => stats.valueFor(a.kind) >= a.goal)
        .length;
    // Primer logro que falta (o el último si ya están todos).
    var current = achievements.indexWhere(
      (a) => stats.valueFor(a.kind) < a.goal,
    );
    if (current < 0) current = achievements.length - 1;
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
              ('${stats.bestStreak}', 'Mejor racha'),
            ],
            playful: playful,
          ),
          const SizedBox(height: 10),
          SceneText('$done de ${achievements.length} logros', fontSize: 20),
          const SizedBox(height: 8),
          for (var i = 0; i < achievements.length; i++)
            _Node(
              key: i == current ? _target : null,
              achievement: achievements[i],
              value: stats.valueFor(achievements[i].kind),
              // Zigzag: izquierda, centro, derecha, centro...
              align: const [-0.6, 0.0, 0.6, 0.0][i % 4],
              nextAlign: i + 1 < achievements.length
                  ? const [-0.6, 0.0, 0.6, 0.0][(i + 1) % 4]
                  : null,
              playful: playful,
            ),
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
    required this.achievement,
    required this.value,
    required this.align,
    required this.nextAlign,
    required this.playful,
  });

  final Achievement achievement;
  final int value;
  final double align;
  final double? nextAlign;
  final bool playful;

  @override
  Widget build(BuildContext context) {
    final reached = value >= achievement.goal;
    final size = achievement.medal ? 84.0 : 70.0;
    final color = achievement.medal
        ? PlayfulColors.orange
        : PlayfulColors.yellow;
    final outline = playful ? PlayfulColors.outline : AppColors.gold;
    return SizedBox(
      height: 132,
      child: CustomPaint(
        painter: _Trail(
          from: align,
          to: nextAlign,
          color: playful ? Colors.white : AppColors.goldSoft,
        ),
        child: Align(
          alignment: Alignment(align, -1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: reached
                      ? (playful ? color : Colors.white)
                      : const Color(0xFFE9E6E0),
                  border: Border.all(
                    color: reached ? outline : const Color(0xFFBDB8AF),
                    width: playful ? 3 : 1.4,
                  ),
                ),
                child: Icon(
                  reached
                      ? (achievement.medal
                            ? Icons.military_tech_rounded
                            : Icons.star_rounded)
                      : Icons.lock_outline_rounded,
                  size: size * 0.55,
                  color: reached
                      ? (playful ? Colors.white : AppColors.gold)
                      : const Color(0xFF9E998F),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  reached
                      ? achievement.title
                      : '${achievement.title} · ${value.clamp(0, achievement.goal)}/${achievement.goal}',
                  style: TextStyle(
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
