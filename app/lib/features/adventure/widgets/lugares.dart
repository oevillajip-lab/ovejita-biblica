// Lugares del mapa: cuáles hay, cuáles están descubiertos y su ventana.
part of '../world_map_screen.dart';

extension _Lugares on _WorldMapScreenState {
  List<_Place> _places(AdventureMap map, MapOverview view) {
    final places = <_Place>[
      for (var i = 0; i < map.zones.length; i++)
        if (map.zones[i].pin?.map == widget.mapId)
          _Place(
            label: map.zones[i].pin!.label,
            x: map.zones[i].pin!.x,
            y: map.zones[i].pin!.y,
            side: map.zones[i].pin!.side,
            first: i,
            last: i,
            ready: map.zones[i].ready,
            zone: i,
            zonas: [map.zones[i].id],
            camino: map.zones[i].pin!.camino,
          ),
      for (final r in view.regions)
        () {
          final idx = r.zoneIds.map(map.zoneIndex).where((i) => i >= 0).toList()
            ..sort();
          return _Place(
            label: r.label,
            x: r.x,
            y: r.y,
            side: r.side,
            first: idx.first,
            last: idx.last,
            ready: true,
            opens: r.opens,
            zonas: r.zoneIds,
            camino: r.camino,
          );
        }(),
    ];
    places.sort((a, b) => a.first.compareTo(b.first));
    return places;
  }

  /// Un lugar se descubre al completar la zona que lo cuenta.
  bool _descubierto(AdventureMap map, MapLugar l, int done) {
    final z = l.zona == null ? -1 : map.zoneIndex(l.zona!);
    if (z < 0) return true;
    return done >= map.firstStopIndex(z) + map.zones[z].stops.length;
  }

  void _verLugar(AdventureMap map, MapLugar l, bool abierto) {
    final z = l.zona == null ? -1 : map.zoneIndex(l.zona!);
    final mensaje = abierto
        ? [
            if (l.texto.isNotEmpty) l.texto,
            if (l.cita.isNotEmpty) l.cita,
          ].join('\n\n')
        : Interfaz.f(
            'adventure.lugares.completa_para_descubrir_lo_que_paso',
            'Completa «{1}» para descubrir lo que pasó en {2}.',
            [
              z >= 0
                  ? map.zones[z].name
                  : Interfaz.t('adventure.lugares.el_viaje', 'el viaje'),
              l.nombre,
            ],
          );
    unawaited(
      showGameDialog(
        context,
        title: l.nombre,
        message: mensaje.isEmpty ? l.nombre : mensaje,
        picture: abierto
            ? const Icon(
                Icons.place_rounded,
                size: 56,
                color: PlayfulColors.red,
              )
            : const IconoJuego(IconoJuego.candado, size: 60),
      ),
    );
  }
}
