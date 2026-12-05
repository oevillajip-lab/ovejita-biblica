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
import '../../core/sound/musica.dart';
import '../../core/interfaz/interfaz.dart';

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
  LecturaEnCurso? _lectura;

  @override
  void initState() {
    super.initState();
    unawaited(Musica.instance.entrar('historia'));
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
      // Siempre de donde va: primero las que no vio de la zona actual,
      // después las que no vio de las zonas anteriores, y si ya vio todas,
      // cualquiera de las zonas a las que llegó.
      final zonas = [
        for (final z in map.zones)
          if (reached.contains(z.id)) z.id,
      ].reversed.toList();
      Historia? elegida;
      for (final z in zonas) {
        final nuevas = StoryCatalog.ofZone(z)
            .where((h) => !StoryCatalog.vista(h))
            .toList();
        if (nuevas.isNotEmpty) {
          elegida = nuevas.first;
          break;
        }
      }
      final pool = StoryCatalog.all
          .where((h) => reached.contains(h.zona))
          .toList();
      final list = elegida != null
          ? [elegida]
          : (pool.isEmpty ? StoryCatalog.all : pool);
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
    // Para ganar la Lámpara: el servidor mide que la haya mirado.
    final lectura = widget.reward
        ? await AppScope.of(context)
              .empezarLectura('historia', '${h.zona}|${h.titulo}')
        : null;
    if (!mounted) return;
    setState(() {
      _h = h;
      _lectura = lectura;
    });
  }

  @override
  void dispose() {
    unawaited(Musica.instance.volverAlFondo());
    super.dispose();
  }

  Future<void> _finish() async {
    final h = _h;
    if (h != null) await avisarPersonajesNuevos(context, h);
    if (!mounted) return;
    var premio = PremioLectura.ninguno;
    final lectura = _lectura;
    if (widget.reward && lectura != null) {
      premio = await AppScope.of(context).terminarLectura(lectura);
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
              GameTopBar(
                title:
                    h?.titulo ??
                    Interfaz.t('story.story_watch_screen.historia', 'Historia'),
              ),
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
                                          id: 'story.story_watch_screen.boton',
                                          label:
                                              _premio == PremioLectura.lampara
                                              ? Interfaz.t(
                                                  'story.story_watch_screen.gane_una_lampara',
                                                  '¡Gané una Lámpara!',
                                                )
                                              : Interfaz.t(
                                                  'story.story_watch_screen.volver',
                                                  'Volver',
                                                ),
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
