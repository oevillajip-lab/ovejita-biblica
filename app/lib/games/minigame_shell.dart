import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/mascot/mascot_mood.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_style.dart';
import '../core/ui/app_background.dart';
import '../core/ui/app_button.dart';
import '../core/ui/economy_icons.dart';
import '../core/ui/nav_buttons.dart';
import '../core/ui/rewards.dart';
import '../features/mascot/mascot_avatar.dart';
import '../features/stop_games/games/game_common.dart';

enum _Stage { ready, starting, playing, result }

/// Marco de los minijuegos del inicio: empezar gasta una Lámpara, se juega
/// y al final el servidor da unos pocos Pasos (con tope por día).
class MinigameShell extends StatefulWidget {
  const MinigameShell({
    super.key,
    required this.title,
    required this.description,
    required this.builder,
  });

  final String title;

  /// Qué hay que hacer (se muestra antes de empezar).
  final String description;

  /// Arma el juego; llama a `onFinish` con las estrellas.
  final Widget Function(BuildContext context, GameFinished onFinish) builder;

  @override
  State<MinigameShell> createState() => _MinigameShellState();
}

class _MinigameShellState extends State<MinigameShell> {
  _Stage _stage = _Stage.ready;
  int? _playId;
  int _round = 0;
  int _stars = 0;
  Map<String, dynamic>? _reward;
  bool _saving = false;

  Future<void> _start() async {
    setState(() => _stage = _Stage.starting);
    final play = await AppScope.of(context).startPlay('minijuego');
    if (!mounted) return;
    if (play.playId == null) {
      setState(() => _stage = _Stage.ready);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(play.error!)));
      return;
    }
    setState(() {
      _playId = play.playId;
      _round++;
      _stage = _Stage.playing;
    });
  }

  Future<void> _finished(int stars) async {
    setState(() {
      _stars = stars;
      _stage = _Stage.result;
      _saving = true;
      _reward = null;
    });
    final app = AppScope.of(context);
    final before = app.level.level;
    final data = await app.finishMinigame(_playId!, stars);
    if (!mounted) return;
    setState(() {
      _reward = data;
      _saving = false;
    });
    if (app.level.level > before) await showLevelUp(context, app.level.level);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final characterId = app.mascot?.characterId ?? 'ovejita';
    final playful = AppStyleData.of(context).isPlayful;
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              GameTopBar(title: widget.title),
              Expanded(
                child: switch (_stage) {
                  _Stage.playing => KeyedSubtree(
                    key: ValueKey(_round),
                    child: widget.builder(context, _finished),
                  ),
                  _Stage.ready || _Stage.starting => LayoutBuilder(
                    builder: (context, box) => ListView(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                      children: [
                        _Card(
                          playful: playful,
                          child: Text(
                            widget.description,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 19,
                              height: 1.35,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Center(
                          child: MascotAvatar(
                            characterId: characterId,
                            mood: MascotMood.playing,
                            size: box.maxWidth * 0.45,
                          ),
                        ),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Usa 1 ',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                                backgroundColor: Color(0xCCFFFFFF),
                              ),
                            ),
                            LamparaIcon(size: 22),
                          ],
                        ),
                        const SizedBox(height: 8),
                        AppButton(
                          label: _stage == _Stage.starting
                              ? 'Encendiendo…'
                              : '¡Jugar!',
                          color: PlayfulColors.green,
                          icon: const Icon(Icons.play_arrow_rounded),
                          onPressed: _stage == _Stage.starting ? null : _start,
                        ),
                      ],
                    ),
                  ),
                  _Stage.result => LayoutBuilder(
                    builder: (context, box) => ListView(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                      children: [
                        Center(
                          child: MascotAvatar(
                            characterId: characterId,
                            mood: _stars >= 2
                                ? MascotMood.celebrating
                                : MascotMood.happy,
                            size: box.maxWidth * 0.42,
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < 3; i++)
                              Icon(
                                i < _stars
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                size: 56,
                                color: const Color(0xFFFFC93C),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _Card(
                          playful: playful,
                          child: _saving
                              ? const Center(child: CircularProgressIndicator())
                              : Column(
                                  children: [
                                    Text(
                                      _stars >= 2
                                          ? '¡Muy bien!'
                                          : '¡Buen intento!',
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    RewardRow(
                                      steps:
                                          (_reward?['steps_awarded'] as num?)
                                              ?.toInt() ??
                                          0,
                                      alignment: MainAxisAlignment.center,
                                      size: 22,
                                    ),
                                  ],
                                ),
                        ),
                        const SizedBox(height: 18),
                        AppButton(
                          label: 'Jugar otra vez',
                          color: PlayfulColors.green,
                          onPressed: _saving ? null : _start,
                        ),
                        const SizedBox(height: 10),
                        AppButton(
                          label: 'Volver',
                          compact: true,
                          color: PlayfulColors.blue,
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                      ],
                    ),
                  ),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, required this.playful});

  final Widget child;
  final bool playful;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(
        color: playful ? PlayfulColors.outline : AppColors.goldSoft,
        width: playful ? 3 : 1,
      ),
    ),
    child: child,
  );
}
