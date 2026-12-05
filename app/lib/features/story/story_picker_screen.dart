import '../../core/guias/ayuda_al_entrar.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/content/historias.dart';
import '../../core/content/story_catalog.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/nav_buttons.dart';
import '../adventure/adventure_map.dart';
import 'story_watch_screen.dart';
import '../../core/resources/recursos.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../../core/interfaz/boton_servidor.dart';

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
      SnackBar(
        content: Text(
          Interfaz.t(
            'story.story_picker_screen.sigue_jugando_el_modo_aventu',
            'Sigue jugando el modo Aventura para descubrir esta historia.',
          ),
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
    return AyudaAlEntrar(
      clave: 'historias',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t(
                    'story.story_picker_screen.historias',
                    'Historias',
                  ),
                ),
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
                                ? Interfaz.f(
                                    'story.story_picker_screen.descubriste_de_avanza_en_la_aventura',
                                    'Descubriste {1} de {2}. ¡Avanza en la Aventura para descubrir más!',
                                    [open, StoryCatalog.all.length],
                                  )
                                : Interfaz.t(
                                    'story.story_picker_screen.descubriste_todas_las_historias',
                                    '¡Descubriste todas las historias!',
                                  ),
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
                      : CustomScrollView(
                          slivers: [
                            // Por zona, en el orden de la aventura, cada una
                            // con su título y cuántas se descubrieron.
                            for (final z in map.zones)
                              if (StoryCatalog.ofZone(z.id).isNotEmpty) ...[
                                SliverToBoxAdapter(
                                  child: _TituloZona(
                                    nombre: z.name,
                                    abiertas: StoryCatalog.ofZone(z.id)
                                        .where(
                                          (h) => StoryCatalog.isUnlocked(
                                            h,
                                            stops,
                                            done,
                                          ),
                                        )
                                        .length,
                                    total: StoryCatalog.ofZone(z.id).length,
                                  ),
                                ),
                                SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    0,
                                    14,
                                    6,
                                  ),
                                  sliver: SliverGrid.count(
                                    crossAxisCount: 2,
                                    mainAxisSpacing: 12,
                                    crossAxisSpacing: 12,
                                    childAspectRatio: 0.92,
                                    children: [
                                      for (final h in StoryCatalog.ofZone(z.id))
                                        _card(
                                          h,
                                          StoryCatalog.isUnlocked(
                                            h,
                                            stops,
                                            done,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 16),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(Historia h, bool open) {
    return BotonServidor(
      id: 'story.story_picker_screen.toque_toque',
      child: GestureDetector(
        onTap: open
            ? () => Navigator.of(context).push(
                RutaServidor<void>(
                  builder: (_) => StoryWatchScreen(historia: h),
                ),
              )
            : _locked,
        child: Container(
          decoration: BoxDecoration(
            color: open ? Colors.white : const Color(0xFFF1ECE3),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: open ? const Color(0xFF5D4037) : const Color(0xFFBFB3A3),
              width: 3,
            ),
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
                // Abierta: su escena. Cerrada: solo el candado (no hace falta
                // tener descargada la imagen de una zona que no se abrió).
                child: open
                    ? Image(
                        image: ResizeImage(
                          Recursos.instance.imagen(h.fondo),
                          width: 400,
                        ),
                        fit: BoxFit.cover,
                      )
                    : const Center(
                        child: Icon(
                          Icons.lock_rounded,
                          color: Color(0xFFA89D88),
                          size: 40,
                        ),
                      ),
              ),
              // Siempre el lugar de dos renglones: todas las tarjetas parejas.
              SizedBox(
                height: 52,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      h.titulo,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        height: 1.15,
                        color: open
                            ? const Color(0xFF3E2723)
                            : const Color(0xFF8F8576),
                      ),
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

/// Título de una zona en la lista: en su propia etiqueta clara, así se lee
/// igual con el cielo de día o de noche detrás.
class _TituloZona extends StatelessWidget {
  const _TituloZona({
    required this.nombre,
    required this.abiertas,
    required this.total,
  });

  final String nombre;
  final int abiertas;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xF2FFFFFF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF5D4037), width: 2),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                nombre,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF3E2723),
                ),
              ),
            ),
            Text(
              '$abiertas/$total',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: Color(0xFF6D4C41),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
