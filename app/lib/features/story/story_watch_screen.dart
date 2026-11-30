import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/app_state.dart';
import '../../core/content/historias.dart';
import '../../core/content/story_catalog.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/economy_icons.dart';
import '../../core/ui/nav_buttons.dart';
import '../adventure/adventure_map.dart';
import 'story_player.dart';
import '../../core/ui/aviso_conexion.dart';
import '../album/descubiertos.dart';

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
  PremioLectura _premio = PremioLectura.ninguno;
  DateTime _openedAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    final dada = widget.historia;
    if (dada != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _mostrar(dada));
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
      _mostrar(list[math.Random().nextInt(list.length)]);
    });
  }

  /// Muestra la historia solo con todos sus dibujos en el teléfono; si falta
  /// algo y no se puede bajar, ya se avisó y se vuelve atrás.
  Future<void> _mostrar(Historia h) async {
    final ok = await asegurarRecursos(context, claves: h.recursos);
    if (!mounted) return;
    if (!ok) {
      Navigator.of(context).maybePop();
      return;
    }
    // Lo que ya vio queda en el álbum (la historia y sus personajes).
    unawaited(StoryCatalog.markSeen(h));
    setState(() {
      _h = h;
      _openedAt = DateTime.now();
    });
  }

  Future<void> _finish() async {
    final h = _h;
    if (h != null) await avisarPersonajesNuevos(context, h);
    if (!mounted) return;
    var premio = PremioLectura.ninguno;
    if (widget.reward) {
      premio = await AppScope.of(context).readBibleChapter(openedAt: _openedAt);
    }
    if (mounted) {
      setState(() {
        _done = true;
        _premio = premio;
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
                                          LamparaIcon(
                                            size: 110,
                                            lit:
                                                _premio !=
                                                PremioLectura.ninguno,
                                          ),
                                        if (_premio == PremioLectura.pendiente)
                                          const Padding(
                                            padding: EdgeInsets.only(top: 12),
                                            child: PremioPendienteAviso(),
                                          ),
                                        const SizedBox(height: 12),
                                        AppButton(
                                          label:
                                              _premio == PremioLectura.lampara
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
