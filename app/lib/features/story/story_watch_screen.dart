import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/content/historias.dart';
import '../../core/content/story_catalog.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/economy_icons.dart';
import '../../core/ui/nav_buttons.dart';
import '../adventure/adventure_map.dart';
import 'story_player.dart';

/// Mini historia con dibujos. Para los que todavía no leen (3 a 6 años) vale
/// como "leer un capítulo": al terminarla gana una Lámpara (una vez por día).
/// Desde el álbum se puede ver cualquier historia ya descubierta, sin premio.
class StoryWatchScreen extends StatefulWidget {
  const StoryWatchScreen({super.key, this.historia, this.reward = true});

  final Historia? historia;
  final bool reward;

  @override
  State<StoryWatchScreen> createState() => _StoryWatchScreenState();
}

class _StoryWatchScreenState extends State<StoryWatchScreen> {
  Historia? _h;
  bool _done = false;
  bool _gotLamp = false;

  @override
  void initState() {
    super.initState();
    if (widget.historia != null) {
      _h = widget.historia;
      return;
    }
    Future.wait([AdventureMap.load(), StoryCatalog.load()]).then((r) {
      final map = r.first as AdventureMap;
      if (!mounted) return;
      // Historias de las zonas a las que ya llegó.
      final done = AppScope.of(context).stopsDone;
      var acc = 0;
      final reached = <String>{};
      for (final z in map.zones) {
        reached.add(z.id);
        acc += z.stops.length;
        if (acc > done) break;
      }
      final pool = StoryCatalog.all
          .where((h) => reached.contains(h.zona))
          .toList();
      final list = pool.isEmpty ? StoryCatalog.all : pool;
      if (list.isEmpty) {
        // Todavía no hay historias en el teléfono (sin conexión la primera
        // vez): vuelve atrás en lugar de quedarse en blanco.
        Navigator.of(context).maybePop();
        return;
      }
      setState(() => _h = list[math.Random().nextInt(list.length)]);
    });
  }

  Future<void> _finish() async {
    var got = false;
    if (widget.reward) got = await AppScope.of(context).readBibleChapter();
    if (mounted) {
      setState(() {
        _done = true;
        _gotLamp = got;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = _h;
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              GameTopBar(title: h?.titulo ?? 'Historia'),
              Expanded(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: PlayfulColors.outline, width: 4),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: h == null
                        ? const Center(child: CircularProgressIndicator())
                        : Stack(
                            children: [
                              Positioned.fill(
                                child: StoryPlayer(
                                  historia: h,
                                  onFinish: _finish,
                                ),
                              ),
                              if (_done)
                                Positioned.fill(
                                  child: Container(
                                    color: const Color(0x99000000),
                                    alignment: Alignment.center,
                                    padding: const EdgeInsets.all(24),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (widget.reward)
                                          LamparaIcon(size: 110, lit: _gotLamp),
                                        const SizedBox(height: 12),
                                        AppButton(
                                          label: _gotLamp
                                              ? '¡Gané una Lámpara!'
                                              : 'Volver',
                                          color: PlayfulColors.green,
                                          onPressed: () =>
                                              Navigator.of(context).pop(),
                                        ),
                                      ],
                                    ),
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
      ),
    );
  }
}
