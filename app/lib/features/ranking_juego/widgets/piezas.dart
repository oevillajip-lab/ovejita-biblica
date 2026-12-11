part of '../ranking_juego_screen.dart';

/// Arriba: el dibujo del juego, la ovejita festejando y mis números.
class _Cabecera extends StatelessWidget {
  const _Cabecera({
    required this.nombre,
    required this.portada,
    required this.characterId,
    required this.yo,
  });

  final String nombre;
  final String? portada;
  final String characterId;
  final Map<String, dynamic>? yo;

  @override
  Widget build(BuildContext context) {
    final record = (yo?['record'] as num?)?.toInt();
    final puesto = (yo?['puesto'] as num?)?.toInt();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xF2FFFBF0),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF5D4037), width: 2.5),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width: 84,
              height: 84,
              child: portada == null
                  ? const ColoredBox(color: Color(0xFFBFE6F7))
                  : GameImage('assets/juegos/$portada', fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF3E2723),
                  ),
                ),
                const SizedBox(height: 4),
                if (record != null)
                  Text(
                    Interfaz.f('ranking_juego.mi_record', 'Tu récord: {1}', [
                      numeroCompleto(record),
                    ]),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                if (puesto != null)
                  Text(
                    Interfaz.f('ranking_juego.mi_puesto', 'Puesto {1}', [
                      puesto,
                    ]),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          MascotAvatar(
            characterId: characterId,
            mood: MascotMood.celebrating,
            size: 76,
          ),
        ],
      ),
    );
  }
}

/// Botón de juego (como los demás de la app) para elegir Récord o Total. El
/// elegido queda hundido y amarillo; el otro, azul y listo para tocar.
class _Pestana extends StatelessWidget {
  const _Pestana({
    required this.id,
    required this.texto,
    required this.icono,
    required this.elegida,
    required this.onTap,
  });

  final String id;
  final String texto;
  final IconData icono;
  final bool elegida;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AnimatedPadding(
    duration: const Duration(milliseconds: 120),
    // Hundido: como un botón apretado.
    padding: EdgeInsets.only(top: elegida ? 4 : 0, bottom: elegida ? 0 : 4),
    child: AppButton(
      id: id,
      label: texto,
      compact: true,
      color: elegida ? PlayfulColors.yellow : PlayfulColors.blue,
      icon: Icon(elegida ? Icons.check_circle_rounded : icono),
      onPressed: onTap,
    ),
  );
}

class _Fila extends StatelessWidget {
  const _Fila({required this.fila, required this.onPerfil});

  final Map<String, dynamic> fila;
  final VoidCallback onPerfil;

  /// Oro, plata y bronce para los tres primeros.
  static const _medallas = [
    Color(0xFFFFC93C),
    Color(0xFFC0C6CC),
    Color(0xFFD08A4E),
  ];

  @override
  Widget build(BuildContext context) {
    final puesto = (fila['puesto'] as num?)?.toInt() ?? 0;
    final yo = fila['es_yo'] == true;
    final medalla = puesto >= 1 && puesto <= 3 ? _medallas[puesto - 1] : null;
    final nombre = '${fila['nombre'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: BotonServidor(
        id: 'ranking_juego.fila',
        child: GestureDetector(
          onTap: onPerfil,
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
            decoration: BoxDecoration(
              color: yo ? const Color(0xFFFFF3C4) : const Color(0xF2FFFFFF),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: yo ? const Color(0xFFFFB300) : const Color(0x335D4037),
                width: yo ? 2.5 : 1.5,
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 42,
                  height: 42,
                  child: medalla == null
                      ? Center(
                          child: Text(
                            '$puesto',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        )
                      : Stack(
                          alignment: Alignment.center,
                          children: [
                            Icon(
                              Icons.emoji_events_rounded,
                              size: 42,
                              color: medalla,
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                '$puesto',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  shadows: Halo.sin,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(width: 6),
                PlayerAvatar(
                  characterId: '${fila['personaje'] ?? 'ovejita'}',
                  colorId: fila['color'] as String?,
                  size: 44,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    yo
                        ? Interfaz.f('ranking_juego.tu', '{1} (tú)', [nombre])
                        : nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  numeroCompleto((fila['valor'] as num?)?.toInt() ?? 0),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF3E2723),
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Sin conexión: el ranking se ve con internet; los puntos se suman al
/// volver.
class _SinConexion extends StatelessWidget {
  const _SinConexion({required this.onReintentar});

  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 72,
            color: Color(0xFF42A5F5),
          ),
          const SizedBox(height: 12),
          Text(
            Interfaz.t(
              'ranking_juego.sin_conexion',
              'Conéctate a internet para ver el ranking. Tus puntos se suman cuando vuelvas a tener conexión.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          AppButton(
            id: 'ranking_juego.reintentar',
            label: Interfaz.t('ranking_juego.reintentar', 'Reintentar'),
            compact: true,
            color: PlayfulColors.blue,
            onPressed: onReintentar,
          ),
        ],
      ),
    ),
  );
}
