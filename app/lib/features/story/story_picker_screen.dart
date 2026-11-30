import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/content/historias.dart';
import '../../core/content/story_catalog.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/nav_buttons.dart';
import '../adventure/adventure_map.dart';
import 'story_watch_screen.dart';
import '../../core/resources/recursos.dart';

/// Elegir historia: se ven todas; las de zonas ya alcanzadas en la aventura
/// se pueden mirar, las demás quedan con candado e invitan a avanzar.
class StoryPickerScreen extends StatefulWidget {
  const StoryPickerScreen({super.key});

  @override
  State<StoryPickerScreen> createState() => _StoryPickerScreenState();
}

class _StoryPickerScreenState extends State<StoryPickerScreen> {
  AdventureMap? _map;

  @override
  void initState() {
    super.initState();
    AdventureMap.load().then((map) {
      if (mounted) setState(() => _map = map);
    });
  }

  void _locked() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Sigue jugando el modo Aventura para descubrir esta historia.',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final map = _map;
    final done = AppScope.of(context).stopsDone;
    final stops = {
      for (final z in map?.zones ?? const <MapZone>[]) z.id: z.stops.length,
    };
    final open = map == null
        ? 0
        : StoryCatalog.all
              .where((h) => StoryCatalog.isUnlocked(h, stops, done))
              .length;
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              const GameTopBar(title: 'Historias'),
              if (map != null)
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xF2FFFFFF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFF5D4037),
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.map_rounded, color: Color(0xFF6D4C41)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          open < StoryCatalog.all.length
                              ? 'Descubriste $open de ${StoryCatalog.all.length}. '
                                    '¡Avanza en la Aventura para descubrir más!'
                              : '¡Descubriste todas las historias!',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF3E2723),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: map == null
                    ? const Center(child: CircularProgressIndicator())
                    : GridView.count(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                        crossAxisCount: 2,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.92,
                        children: [
                          for (final h in StoryCatalog.all)
                            _card(h, StoryCatalog.isUnlocked(h, stops, done)),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(Historia h, bool open) {
    Widget img = Image(
      image: ResizeImage(Recursos.instance.imagen(h.fondo), width: 400),
      fit: BoxFit.cover,
    );
    if (!open) {
      img = ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          0.33, 0.33, 0.33, 0, 0, //
          0.33, 0.33, 0.33, 0, 0,
          0.33, 0.33, 0.33, 0, 0,
          0, 0, 0, 0.55, 0,
        ]),
        child: img,
      );
    }
    return GestureDetector(
      onTap: open
          ? () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => StoryWatchScreen(historia: h),
              ),
            )
          : _locked,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF5D4037), width: 3),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 6,
              offset: Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  img,
                  if (!open)
                    const Center(
                      child: CircleAvatar(
                        radius: 24,
                        backgroundColor: Color(0xCC3E2723),
                        child: Icon(
                          Icons.lock_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Text(
                // Bloqueada: el nombre igual se ve, apagado (todavía no se
                // descubrió).
                h.titulo,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                  color: open
                      ? const Color(0xFF3E2723)
                      : const Color(0xFF9E958A),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
