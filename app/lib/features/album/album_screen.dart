import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/app_scope.dart';
import '../../core/content/historias.dart';
import '../../core/content/story_catalog.dart';
import '../../core/content/personajes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../adventure/adventure_map.dart';
import '../story/story_watch_screen.dart';

/// Álbum (pasaporte bíblico): personajes descubiertos en la aventura,
/// accesorios ganados y números del jugador.
class AlbumScreen extends StatefulWidget {
  const AlbumScreen({super.key});

  @override
  State<AlbumScreen> createState() => _AlbumScreenState();
}

class _AlbumScreenState extends State<AlbumScreen> {
  late final Future<(AdventureMap, AccessoryCatalog)> _data = Future.wait([
    AdventureMap.load(),
    AccessoryCatalog.load(),
  ]).then((r) => (r[0] as AdventureMap, r[1] as AccessoryCatalog));
  int _tab = 0;

  /// Personajes descubiertos según las paradas completadas: los de cada
  /// zona se reparten a lo largo de sus paradas.
  Set<String> _discovered(AdventureMap map, int done) {
    final out = <String>{};
    var start = 0;
    for (final z in map.zones) {
      final ids = personajesPorZona[z.id] ?? const [];
      final n = z.stops.length;
      for (var j = 0; j < ids.length && n > 0; j++) {
        final need = start + ((j + 1) * n / ids.length).ceil();
        if (done >= need) out.add(ids[j]);
      }
      start += n;
    }
    // Quien aparece en una historia ya abierta también queda descubierto:
    // si ya lo vio, no puede seguir con candado.
    final stops = {for (final z in map.zones) z.id: z.stops.length};
    for (final h in StoryCatalog.all) {
      if (StoryCatalog.isUnlocked(h, stops, done)) out.addAll(h.personajes);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              const GameTopBar(title: 'Mi álbum'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    for (final (i, label) in const [
                      (0, 'Personajes'),
                      (1, 'Accesorios'),
                      (2, 'Mis números'),
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: ChoiceChip(
                            label: SizedBox(
                              width: double.infinity,
                              child: Text(label, textAlign: TextAlign.center),
                            ),
                            selected: _tab == i,
                            showCheckmark: false,
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: _tab == i
                                  ? Colors.white
                                  : AppColors.textPrimary,
                            ),
                            selectedColor: playful
                                ? PlayfulColors.purple
                                : AppColors.gold,
                            backgroundColor: Colors.white,
                            onSelected: (_) => setState(() => _tab = i),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                    border: Border.all(
                      color: playful
                          ? PlayfulColors.outline
                          : AppColors.goldSoft,
                      width: playful ? 3 : 1,
                    ),
                  ),
                  child: FutureBuilder<(AdventureMap, AccessoryCatalog)>(
                    future: _data,
                    builder: (context, snap) {
                      final d = snap.data;
                      if (d == null) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final app = AppScope.of(context);
                      final found = _discovered(d.$1, app.stopsDone);
                      return switch (_tab) {
                        0 => _Characters(
                          map: d.$1,
                          found: found,
                          stopsDone: app.stopsDone,
                        ),
                        1 => _Accessories(
                          catalog: d.$2,
                          owned: app.ownedAccessories,
                          zoneNames: [for (final z in d.$1.zones) z.name],
                        ),
                        _ => _Numbers(
                          found: found.length,
                          totalChars: personajes.length,
                          accessories: app.ownedAccessories.length,
                          totalAcc: d.$2.items.length,
                          totalStops: d.$1.totalStops,
                        ),
                      };
                    },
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

class _Characters extends StatelessWidget {
  const _Characters({
    required this.map,
    required this.found,
    required this.stopsDone,
  });

  final AdventureMap map;
  final Set<String> found;
  final int stopsDone;

  @override
  Widget build(BuildContext context) {
    final byId = {for (final p in personajes) p.id: p};
    final stops = {for (final z in map.zones) z.id: z.stops.length};
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        for (final z in map.zones)
          if ((personajesPorZona[z.id] ?? const []).isNotEmpty) ...[
            // Nombre de la zona en su propia fila; debajo, una ficha por
            // historia (con su título) que se acomoda en varias líneas.
            Text(
              z.name,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
              ),
            ),
            if (StoryCatalog.ofZone(z.id).isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final h in StoryCatalog.ofZone(z.id))
                    _StoryChip(
                      historia: h,
                      unlocked: StoryCatalog.isUnlocked(h, stops, stopsDone),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 6),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.78,
              children: [
                for (final id in personajesPorZona[z.id]!)
                  _Card(
                    image: byId[id]!.imagen,
                    name: byId[id]!.nombre,
                    unlocked: found.contains(id),
                    secretName: true,
                  ),
              ],
            ),
            const SizedBox(height: 16),
          ],
      ],
    );
  }
}

/// Ficha de una historia: con su título si ya se descubrió; con candado si
/// todavía falta avanzar en esa zona.
class _StoryChip extends StatelessWidget {
  const _StoryChip({required this.historia, required this.unlocked});

  final Historia historia;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    // Cerrada: solo un candado apagado; el título aparece al abrirla.
    if (!unlocked) {
      return GestureDetector(
        onTap: () => ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Sigue avanzando en esta zona del mapa para descubrirla.',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        child: Container(
          width: 52,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFF1EFEA),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFDDD8CC), width: 1.5),
          ),
          child: const Icon(
            Icons.lock_rounded,
            size: 18,
            color: Color(0xFFBDB8AD),
          ),
        ),
      );
    }
    return ActionChip(
      avatar: Icon(Icons.auto_stories_rounded, size: 18, color: AppColors.gold),
      label: Text(
        historia.titulo,
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: AppColors.textPrimary,
        ),
      ),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => StoryWatchScreen(historia: historia, reward: false),
        ),
      ),
    );
  }
}

class _Accessories extends StatelessWidget {
  const _Accessories({
    required this.catalog,
    required this.owned,
    required this.zoneNames,
  });

  final AccessoryCatalog catalog;
  final Map<String, int> owned;
  final List<String> zoneNames;

  @override
  Widget build(BuildContext context) {
    // Primero los ganados (en el orden del catálogo), después los que faltan.
    final items = [...catalog.items]
      ..sort((a, b) {
        final oa = (owned[a.id] ?? 0) > 0 ? 0 : 1;
        final ob = (owned[b.id] ?? 0) > 0 ? 0 : 1;
        return oa != ob ? oa - ob : a.zone - b.zone;
      });
    return GridView.count(
      crossAxisCount: 3,
      padding: const EdgeInsets.all(12),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 0.78,
      children: [
        for (final a in items)
          _Card(
            image: a.image,
            name: (owned[a.id] ?? 0) > 0
                ? a.name
                : (a.zone >= 1 && a.zone <= zoneNames.length
                      ? zoneNames[a.zone - 1]
                      : '???'),
            unlocked: (owned[a.id] ?? 0) > 0,
            count: owned[a.id] ?? 0,
          ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.image,
    required this.name,
    required this.unlocked,
    this.count = 0,
    this.secretName = false,
  });

  final String image;
  final String name;
  final bool unlocked;
  final int count;

  /// Bloqueado no muestra el nombre (personajes): solo el candado.
  final bool secretName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: unlocked ? const Color(0xFFFFF8E1) : const Color(0xFFF1EFEA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: unlocked ? PlayfulColors.orange : const Color(0xFFDDD8CC),
          width: 2,
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                unlocked
                    ? GameImage(image)
                    : const Center(
                        child: Icon(
                          Icons.lock_rounded,
                          color: Color(0xFFBDB8AD),
                          size: 30,
                        ),
                      ),
                if (count > 1)
                  Align(
                    alignment: Alignment.topRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: PlayfulColors.orange,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'x$count',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (unlocked || !secretName) ...[
            const SizedBox(height: 4),
            Text(
              name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: unlocked
                    ? AppColors.textPrimary
                    : const Color(0xFF6D6A63),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Numbers extends StatelessWidget {
  const _Numbers({
    required this.found,
    required this.totalChars,
    required this.accessories,
    required this.totalAcc,
    required this.totalStops,
  });

  final int found;
  final int totalChars;
  final int accessories;
  final int totalAcc;
  final int totalStops;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final names = app.config.economy;
    final rows = <(IconData, String, String)>[
      (Icons.trending_up_rounded, 'Nivel', '${app.level.level}'),
      (Icons.directions_walk_rounded, 'Pasos', '${app.steps}'),
      (Icons.grass_rounded, names.food, '${app.espigas}'),
      (Icons.star_rounded, names.coins, '${app.talentos}'),
      (Icons.light_rounded, 'Lámparas', '${app.lamps}'),
      (
        Icons.flag_rounded,
        'Paradas del mapa',
        '${app.stopsDone} de $totalStops',
      ),
      (Icons.people_alt_rounded, 'Personajes', '$found de $totalChars'),
      (Icons.checkroom_rounded, 'Accesorios', '$accessories de $totalAcc'),
    ];
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        for (final (icon, label, value) in rows)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFEBDDB8), width: 1.5),
            ),
            child: Row(
              children: [
                Icon(icon, color: const Color(0xFFB4541E)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
