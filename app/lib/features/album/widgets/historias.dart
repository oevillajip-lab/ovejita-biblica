// Álbum: página de historias.
part of '../album_screen.dart';

class _PaginaHistorias extends StatelessWidget {
  const _PaginaHistorias({
    required this.titulo,
    required this.historias,
    required this.tiene,
    required this.total,
    required this.abierta,
    required this.estilo,
    required this.tab,
  });

  final String titulo;
  final List<Historia> historias;
  final int tiene;
  final int total;
  final bool Function(Historia) abierta;
  final _Estilo estilo;
  final int tab;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Encabezado(
          titulo: titulo,
          cuenta: '$tiene/$total',
          estilo: estilo,
          tab: tab,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              for (final h in historias)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _FilaHistoria(
                    historia: h,
                    abierta: abierta(h),
                    estilo: estilo,
                    tab: tab,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Historia abierta (se puede ver) o cerrada: su nombre apagado con
/// candado, como algo que todavía no se descubrió.
class _FilaHistoria extends StatelessWidget {
  const _FilaHistoria({
    required this.historia,
    required this.abierta,
    required this.estilo,
    required this.tab,
  });

  final Historia historia;
  final bool abierta;
  final _Estilo estilo;
  final int tab;

  @override
  Widget build(BuildContext context) {
    final forma = BorderRadius.circular(16);
    return Material(
      color: abierta ? estilo.figurita(tab) : estilo.hueco,
      shape: RoundedRectangleBorder(
        borderRadius: forma,
        side: BorderSide(
          color: abierta
              ? (estilo.ninos ? PlayfulColors.outline : AppColors.goldSoft)
              : estilo.bordeHueco,
          width: abierta && estilo.ninos ? 2.5 : 1.5,
        ),
      ),
      child: BotonServidor(
        id: 'album.historias.toque_sigue_avanzando_en_el_mapa_p',
        child: InkWell(
          borderRadius: forma,
          onTap: abierta
              ? () => Navigator.of(context).push(
                  RutaServidor<void>(
                    builder: (_) =>
                        StoryWatchScreen(historia: historia, reward: false),
                  ),
                )
              : () => showGameToast(
                  context,
                  Interfaz.t(
                    'album.historias.sigue_avanzando_en_el_mapa_p',
                    'Sigue avanzando en el mapa para descubrir esta historia.',
                  ),
                ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                abierta
                    ? Icon(
                        Icons.auto_stories_rounded,
                        color: estilo.ninos ? estilo.texto : AppColors.gold,
                      )
                    : const IconoJuego(IconoJuego.candado, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    historia.titulo,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: abierta ? estilo.texto : estilo.candado,
                    ),
                  ),
                ),
                if (abierta)
                  Icon(
                    Icons.play_circle_fill_rounded,
                    size: 28,
                    color: estilo.ninos ? estilo.texto : AppColors.gold,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
