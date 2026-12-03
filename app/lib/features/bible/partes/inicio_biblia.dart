// Biblia: los botones de arriba y la grilla de libros.
part of '../bible_screen.dart';

extension _InicioBiblia on _BibleScreenState {
  /// Mi estudio, Buscar, Planes y Versión: cuatro botones iguales.
  Widget _botones(BuildContext context) => ListenableBuilder(
    listenable: EstudioBiblia.instancia,
    builder: (context, _) => FilaBotones(
      botones: [
        BotonFila(
          titulo: 'Mi estudio',
          imagen: imagenFavorito,
          color: PlayfulColors.purple,
          globo: EstudioBiblia.instancia.marcas.length,
          alTocar: _abrirEstudio,
        ),
        BotonFila(
          titulo: 'Buscar',
          icono: Icons.search_rounded,
          color: PlayfulColors.blue,
          alTocar: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => BuscadorScreen(repository: _repo),
            ),
          ),
        ),
        BotonFila(
          titulo: 'Planes',
          icono: Icons.event_note_rounded,
          color: PlayfulColors.orange,
          alTocar: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PlanesScreen(repository: _repo),
            ),
          ),
        ),
        BotonFila(
          titulo: _repo.translation.abbreviation,
          icono: Icons.translate_rounded,
          color: PlayfulColors.green,
          alTocar: _cambiarVersion,
        ),
      ],
    ),
  );

  /// Los libros del testamento elegido en tres columnas. Si no entran en
  /// el lugar que queda, se mueven solo dentro de su recuadro.
  Widget _libros(List<BibleBook> libros, Set<String> leidos, bool playful) =>
      GridView.count(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 2.1,
        padding: EdgeInsets.zero,
        children: [
          for (final b in libros)
            _TarjetaLibro(
              libro: b,
              leidos: _BibleScreenState._leidosDe(b, leidos),
              playful: playful,
              onTap: () => _pickChapter(b),
            ),
        ],
      );
}

/// Un libro: su nombre y cuántos capítulos leyó, con una barrita.
class _TarjetaLibro extends StatelessWidget {
  const _TarjetaLibro({
    required this.libro,
    required this.leidos,
    required this.playful,
    required this.onTap,
  });

  final BibleBook libro;
  final int leidos;
  final bool playful;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final completo = leidos >= libro.chapters;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 2.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextoUnaLinea(
                libro.name,
                estilo: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: libro.chapters == 0
                            ? 0
                            : leidos / libro.chapters,
                        minHeight: 5,
                        backgroundColor: AppColors.apagado,
                        color: completo
                            ? AppColors.success
                            : (playful ? PlayfulColors.green : AppColors.gold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$leidos/${libro.chapters}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: completo
                          ? AppColors.success
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
