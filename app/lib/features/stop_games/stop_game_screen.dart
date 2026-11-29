import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/profile/age_group.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/rewards.dart';
import '../adventure/adventure_map.dart';
import '../bible/bible_reader_screen.dart';
import '../bible/bible_repository.dart';
import '../mascot/mascot_avatar.dart';
import 'games/atrapar_game.dart';
import 'games/carrera_game.dart';
import 'games/elegir_game.dart';
import 'games/mayores_games.dart';

enum _Phase { intro, playing, result }

/// Una parada del mapa: la ovejita cuenta en una frase lo que pasa, después
/// se juega (el juego depende de la edad) y al final se ganan premios.
class StopGameScreen extends StatefulWidget {
  const StopGameScreen({
    super.key,
    required this.zone,
    required this.zoneNumber,
    required this.stopIndex,
    required this.globalIndex,
  });

  final MapZone zone;
  final int zoneNumber;

  /// Parada dentro de la zona y en todo el mapa.
  final int stopIndex;
  final int globalIndex;

  @override
  State<StopGameScreen> createState() => _StopGameScreenState();
}

class _StopGameScreenState extends State<StopGameScreen> {
  _Phase _phase = _Phase.intro;
  int _stars = 0;
  Map<String, dynamic>? _reward;
  bool _saving = false;
  int _round = 0;

  MapStop get _stop => widget.zone.stops[widget.stopIndex];

  Future<void> _finished(int stars) async {
    setState(() {
      _phase = _Phase.result;
      _stars = stars;
      _saving = true;
    });
    final app = AppScope.of(context);
    final before = app.level.level;
    final data = await app.completeStop(widget.globalIndex, stars);
    if (!mounted) return;
    setState(() {
      _reward = data;
      _saving = false;
    });
    final after = app.level.level;
    if (data != null && after > before) await showLevelUp(context, after);
  }

  Widget _game(AppScopeData s) {
    final kids = s.ageGroup.isKid;
    final easy = s.ageGroup == AgeGroup.kids3to6;
    final characterId = s.characterId;
    if (kids) {
      final cfg = _stop.kidsGame;
      return switch (cfg['tipo']) {
        'atrapar' => AtraparGame(
          key: ValueKey(_round),
          config: cfg,
          easy: easy,
          characterId: characterId,
          onFinish: _finished,
        ),
        'carrera' => CarreraGame(
          key: ValueKey(_round),
          config: cfg,
          easy: easy,
          characterId: characterId,
          onFinish: _finished,
        ),
        _ => ElegirGame(
          key: ValueKey(_round),
          config: cfg,
          easy: easy,
          onFinish: _finished,
        ),
      };
    }
    // Jóvenes y adultos: se alterna trivia, unir y ordenar.
    final kind = widget.stopIndex % 3;
    if (kind == 1 && widget.zone.pairs.length >= 4) {
      return UnirGame(
        key: ValueKey(_round),
        pairs: widget.zone.pairs,
        onFinish: _finished,
      );
    }
    if (kind == 2 && widget.zone.stops.length >= 3) {
      return OrdenarGame(
        key: ValueKey(_round),
        events: [for (final st in widget.zone.stops) st.title],
        onFinish: _finished,
      );
    }
    return TriviaStopGame(
      key: ValueKey(_round),
      questions: widget.zone.questions,
      onFinish: _finished,
    );
  }

  Future<void> _readBible() async {
    final repo = BibleRepository();
    final book = await repo.book(_stop.bookId);
    if (book == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BibleReaderScreen(
          repository: repo,
          book: book,
          chapter: _stop.chapter,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = AppScopeData(app.ageGroup, app.mascot?.characterId ?? 'ovejita');
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              GameTopBar(
                title: widget.zone.name,
                showHome: false,
              ),
              Expanded(
                child: switch (_phase) {
                  _Phase.intro => _Intro(
                    stop: _stop,
                    characterId: s.characterId,
                    onPlay: () => setState(() => _phase = _Phase.playing),
                    onRead: _readBible,
                  ),
                  _Phase.playing => _game(s),
                  _Phase.result => _Result(
                    stars: _stars,
                    reward: _reward,
                    saving: _saving,
                    characterId: s.characterId,
                    onAgain: () => setState(() {
                      _round++;
                      _phase = _Phase.playing;
                    }),
                    onMap: () => Navigator.of(context).pop(true),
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

/// Datos del jugador que usan los juegos.
class AppScopeData {
  const AppScopeData(this.ageGroup, this.characterId);

  final AgeGroup ageGroup;
  final String characterId;
}

class _Intro extends StatelessWidget {
  const _Intro({
    required this.stop,
    required this.characterId,
    required this.onPlay,
    required this.onRead,
  });

  final MapStop stop;
  final String characterId;
  final VoidCallback onPlay;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: playful ? PlayfulColors.outline : AppColors.goldSoft,
                width: playful ? 3 : 1,
              ),
            ),
            child: Column(
              children: [
                Text(
                  stop.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  stop.summary,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    height: 1.35,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Center(
            child: MascotAvatar(
              characterId: characterId,
              mood: MascotMood.greeting,
              talking: true,
              size: box.maxWidth * 0.45,
            ),
          ),
          const SizedBox(height: 8),
          AppButton(
            label: '¡Jugar!',
            color: PlayfulColors.green,
            icon: const Icon(Icons.play_arrow_rounded),
            onPressed: onPlay,
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton.icon(
              onPressed: onRead,
              icon: const Icon(
                Icons.menu_book_rounded,
                color: AppColors.textPrimary,
              ),
              label: const Text(
                'Leer la historia en la Biblia',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xE6FFFFFF),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({
    required this.stars,
    required this.reward,
    required this.saving,
    required this.characterId,
    required this.onAgain,
    required this.onMap,
  });

  final int stars;
  final Map<String, dynamic>? reward;
  final bool saving;
  final String characterId;
  final VoidCallback onAgain;
  final VoidCallback onMap;

  @override
  Widget build(BuildContext context) {
    int n(String k) => (reward?[k] as num?)?.toInt() ?? 0;
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        children: [
          Center(
            child: MascotAvatar(
              characterId: characterId,
              mood: MascotMood.celebrating,
              size: box.maxWidth * 0.45,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 3; i++)
                Icon(
                  i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 58,
                  color: const Color(0xFFFFC93C),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: saving
                ? const Center(child: CircularProgressIndicator())
                : reward == null
                ? const Text(
                    'No se pudo guardar tu avance. Revisa tu conexión y juega de nuevo.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      color: AppColors.textPrimary,
                    ),
                  )
                : Column(
                    children: [
                      Text(
                        reward!['first_time'] == true
                            ? '¡Parada completada!'
                            : '¡Bien jugado!',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      RewardRow(
                        steps: n('steps_awarded'),
                        espigas: n('espigas_awarded'),
                        talentos: n('talentos_awarded'),
                        alignment: MainAxisAlignment.center,
                        size: 22,
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 18),
          AppButton(
            label: 'Volver al mapa',
            color: PlayfulColors.green,
            onPressed: saving ? null : onMap,
          ),
          const SizedBox(height: 10),
          AppButton(
            label: 'Jugar otra vez',
            compact: true,
            color: PlayfulColors.blue,
            onPressed: saving ? null : onAgain,
          ),
        ],
      ),
    );
  }
}
