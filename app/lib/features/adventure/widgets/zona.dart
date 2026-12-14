// Aventura: cartel de cada mundo y el mapa de sus paradas.
part of '../adventure_screen.dart';

/// Cartel con el nombre de la zona, a la entrada de cada zona.
class _ZoneBanner extends StatelessWidget {
  const _ZoneBanner({
    required this.number,
    required this.zone,
    required this.unlocked,
    required this.height,
    this.ganadas = 0,
    this.posibles = 0,
    this.precio,
    this.onUnlock,
  });

  final int number;
  final MapZone zone;
  final bool unlocked;
  final double height;

  /// Estrellas ganadas en las paradas de este mundo y las posibles (3 por
  /// parada). Con 0 posibles no se muestran.
  final int ganadas;
  final int posibles;

  /// Precio para abrirlo (del servidor); null mientras no se sabe.
  final PrecioMundo? precio;

  /// Si la zona se alcanzó pero falta pagar para abrirla.
  final VoidCallback? onUnlock;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      color: const Color(0xFF8DC85A),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4D6),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: PlayfulColors.outline, width: 3),
          boxShadow: const [
            BoxShadow(color: Color(0x33000000), offset: Offset(0, 4)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            unlocked
                ? const Icon(Icons.flag_rounded, color: Color(0xFF8A5A00))
                : const IconoJuego(IconoJuego.candado, size: 28),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Entero en un renglón: si no entra, se achica.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      Interfaz.f(
                        'adventure.adventure_screen.zona',
                        'Zona {1} · {2}',
                        [number, zone.name],
                      ),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (posibles > 0)
                    _TotalEstrellas(ganadas: ganadas, posibles: posibles)
                  else
                    Text(
                      zone.ready
                          ? zone.reference
                          : Interfaz.f(
                              'adventure.adventure_screen.proximamente',
                              '{1} · próximamente',
                              [zone.reference],
                            ),
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            if (onUnlock != null) ...[
              const SizedBox(width: 10),
              BotonServidor(
                id: 'adventure.adventure_screen.abrir_5',
                child: FilledButton.icon(
                  onPressed: onUnlock,
                  icon: precio?.costo == 0
                      ? const EstrellaIcon(size: 20)
                      : const TalentoIcon(size: 20),
                  label: Text(switch (precio?.costo) {
                    null => Interfaz.t(
                      'adventure.adventure_screen.abrir',
                      'Abrir',
                    ),
                    0 => Interfaz.t(
                      'adventure.adventure_screen.gratis',
                      '¡Gratis!',
                    ),
                    final costo => Interfaz.f(
                      'adventure.adventure_screen.abrir_precio',
                      'Abrir · {1}',
                      [costo],
                    ),
                  }),
                  style: FilledButton.styleFrom(
                    backgroundColor: PlayfulColors.green,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ComingSoon extends StatelessWidget {
  const _ComingSoon();

  @override
  Widget build(BuildContext context) => Container(
    height: 160,
    color: const Color(0xFF8DC85A),
    alignment: Alignment.center,
    child: const Icon(Icons.cloud_rounded, size: 80, color: Colors.white),
  );
}

/// Al final de los mundos guardados en el teléfono, sin internet: los que
/// siguen se ven y se bajan al conectarse.
class _ConectateParaMas extends StatelessWidget {
  const _ConectateParaMas();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
    color: const Color(0xFF8DC85A),
    alignment: Alignment.center,
    child: Text(
      Interfaz.t(
        'adventure.sin_conexion.conectate_para_mas',
        'Los mundos que siguen te esperan. Conéctate a internet para recibirlos.',
      ),
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _ZoneView extends StatelessWidget {
  const _ZoneView({
    required this.zone,
    required this.width,
    required this.firstIndex,
    required this.done,
    required this.bob,
    required this.avatar,
    required this.onStop,
    this.misiones = const [],
    required this.onMision,
    this.estrellas = const {},
  });

  /// Estrellas de cada parada hecha, por número de parada en todo el mapa.
  final Map<int, int> estrellas;
  final MapZone zone;
  final double width;
  final int firstIndex;
  final int done;
  final Animation<double> bob;
  final Widget avatar;
  final ValueChanged<int> onStop;
  final List<MisionSecreta> misiones;
  final ValueChanged<MisionSecreta> onMision;

  @override
  Widget build(BuildContext context) {
    final height = width * zone.height / zone.width;
    // Cuanto más paradas tiene un mundo, más chicos tienen que ser los
    // circulitos para no amontonarse. Sale de mapa.json.
    final size = width * zone.tamanoParada;
    final locked = done < firstIndex;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ColorFiltered(
              colorFilter: locked
                  ? const ColorFilter.matrix([
                      0.6, 0.3, 0.1, 0, 20, //
                      0.3, 0.6, 0.1, 0, 20, //
                      0.3, 0.3, 0.4, 0, 20, //
                      0, 0, 0, 1, 0,
                    ])
                  : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
              child: GameImage(zone.imagenFondo!, fit: BoxFit.fill),
            ),
          ),
          // Mundo por capas: encima del fondo liso va el camino y después
          // los dibujos. Todo viene del servidor, nada está en el código.
          if (zone.camino != null)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: CaminoPintado(
                    camino: zone.camino!,
                    color: locked
                        ? const Color(0x55FFFFFF)
                        : const Color(0xCCFFF3D6),
                  ),
                ),
              ),
            ),
          for (final ic in zone.iconosEnOrden)
            // `ancla` dice qué parte del dibujo cae sobre el punto: 1 lo
            // apoya en el piso, 0.5 lo centra.
            Positioned(
              left: (ic.x - ic.ancho / 2) * width,
              top: ic.y * height - ic.alto * height * ic.ancla,
              width: ic.ancho * width,
              height: ic.alto * height,
              child: IgnorePointer(
                child: Transform.flip(
                  flipX: ic.voltear,
                  child: GameImage(ic.imagen, fit: BoxFit.contain),
                ),
              ),
            ),
          for (var i = 0; i < zone.stops.length; i++)
            _StopMarker(
              stop: zone.stops[i],
              number: firstIndex + i + 1,
              status: firstIndex + i < done
                  ? _StopStatus.done
                  : (firstIndex + i == done
                        ? _StopStatus.current
                        : _StopStatus.locked),
              left: zone.stops[i].x * width - size / 2,
              top: zone.stops[i].y * height - size / 2,
              size: size,
              estrellas: estrellas[firstIndex + i] ?? 0,
              dibujo: zone.estrellasParada,
              onTap: () => onStop(i),
            ),
          for (final m in misiones)
            _MarcaSecreta(
              mision: m,
              x:
                  (m.x ??
                      (zone.stops[m.parada.clamp(0, zone.stops.length - 1)].x +
                              0.1)
                          .clamp(0.08, 0.92)) *
                  width,
              y:
                  (m.y ??
                      (zone.stops[m.parada.clamp(0, zone.stops.length - 1)].y -
                              0.05)
                          .clamp(0.05, 0.95)) *
                  height,
              size: size,
              bob: bob,
              onTap: () => onMision(m),
            ),
          // La ovejita del jugador, saltando sobre la parada actual.
          if (done >= firstIndex && done < firstIndex + zone.stops.length)
            AnimatedBuilder(
              animation: bob,
              builder: (context, child) {
                final s = zone.stops[done - firstIndex];
                return Positioned(
                  left: s.x * width - 26,
                  top: s.y * height - size / 2 - 58 - bob.value * 8,
                  child: IgnorePointer(child: child!),
                );
              },
              child: avatar,
            ),
        ],
      ),
    );
  }
}
