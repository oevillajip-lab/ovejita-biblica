import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_scope.dart';
import '../../core/content/historias.dart';
import '../../core/content/personajes.dart';
import '../../core/content/story_catalog.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../adventure/adventure_map.dart';
import 'album_datos.dart';
import '../../core/sound/sonidos.dart';
import '../../core/interfaz/interfaz.dart';

/// Personajes que ya están en el álbum: los de cada zona se reparten a lo
/// largo de sus paradas, y quien aparece en una historia ya abierta también
/// queda descubierto (si ya lo vio, no puede seguir con candado).
Set<String> personajesDescubiertos(AdventureMap map, int done) {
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
  final stops = {for (final z in map.zones) z.id: z.stops.length};
  for (final h in StoryCatalog.all) {
    if (StoryCatalog.isUnlocked(h, stops, done)) out.addAll(h.personajes);
  }
  return out;
}

const _conocidosKey = 'album_personajes_conocidos_v1';

/// Al terminar una historia: si aparecieron personajes que el jugador no
/// tenía, se avisa "¡Descubriste nuevos personajes de la Biblia!" con sus
/// dibujos. Ya quedaron en el álbum al ver la historia.
Future<void> avisarPersonajesNuevos(BuildContext context, Historia h) async {
  final app = AppScope.of(context);
  final prefs = await SharedPreferences.getInstance();
  var conocidos = prefs.getStringList(_conocidosKey)?.toSet();
  if (conocidos == null) {
    // Primera vez: lo que ya tenía no se anuncia como nuevo.
    final map = await AdventureMap.load();
    conocidos = personajesDescubiertos(map, app.albumStops)
      ..removeAll(h.personajes);
  }
  final porId = {for (final p in personajes) p.id: p};
  final nuevos = [
    for (final id in h.personajes)
      if (!conocidos.contains(id) && porId.containsKey(id)) porId[id]!,
  ];
  await prefs.setStringList(
    _conocidosKey,
    {...conocidos, ...h.personajes}.toList(),
  );
  if (nuevos.isEmpty || !context.mounted) return;
  var titulo = Interfaz.t(
    'album.descubiertos.descubriste_nuevos_personajes_de_la_biblia',
    '¡Descubriste nuevos personajes de la Biblia!',
  );
  try {
    titulo = (await AlbumDatos.load()).avisoDescubrir;
  } on Object catch (error) {
    // Sin el archivo del álbum el aviso sale igual, con el título de
    // siempre.
    debugPrint('Álbum: no se pudo leer el título del aviso ($error)');
  }
  if (!context.mounted) return;
  final nombres = [for (final p in nuevos) p.nombre];
  final lista = nombres.length == 1
      ? nombres.first
      : '${nombres.sublist(0, nombres.length - 1).join(', ')} y '
            '${nombres.last}';
  unawaited(Sonidos.instance.tocar('descubrir'));
  await showGameDialog(
    context,
    title: titulo,
    message: nombres.length == 1
        ? Interfaz.f(
            'album.descubiertos.ya_esta_en_tu_album',
            '{1} ya está en tu álbum.',
            [lista],
          )
        : Interfaz.f(
            'album.descubiertos.ya_estan_en_tu_album',
            '{1} ya están en tu álbum.',
            [lista],
          ),
    confirmLabel: Interfaz.t('album.descubiertos.genial', '¡Genial!'),
    picture: Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final p in nuevos.take(4))
          SizedBox(width: 72, height: 90, child: GameImage(p.imagen)),
      ],
    ),
  );
}
