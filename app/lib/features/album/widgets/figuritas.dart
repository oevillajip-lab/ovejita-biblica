// Álbum: página de figuritas.
part of '../album_screen.dart';

class _PaginaFiguritas extends StatelessWidget {
  const _PaginaFiguritas({
    required this.titulo,
    required this.tiene,
    required this.total,
    required this.columnas,
    required this.filas,
    required this.estilo,
    required this.tab,
    required this.figuritas,
  });

  final String titulo;
  final int tiene;
  final int total;
  final int columnas;

  /// Filas de una página llena: las figuritas tienen siempre el mismo
  /// tamaño y ocupan la página (aunque la zona tenga pocas).
  final int filas;
  final _Estilo estilo;
  final int tab;
  final List<_Figurita> figuritas;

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
          child: LayoutBuilder(
            builder: (context, box) {
              const espacio = 12.0;
              final ancho =
                  (box.maxWidth - 32 - espacio * (columnas - 1)) / columnas;
              final alto = (box.maxHeight - 16 - espacio * (filas - 1)) / filas;
              return GridView.count(
                crossAxisCount: columnas,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                mainAxisSpacing: espacio,
                crossAxisSpacing: espacio,
                childAspectRatio: alto <= 0 ? 0.78 : ancho / alto,
                children: [
                  for (final f in figuritas)
                    _FiguritaVista(figurita: f, estilo: estilo, tab: tab),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Figurita {
  const _Figurita({
    required this.imagen,
    required this.nombre,
    required this.tiene,
    required this.onTap,
    this.cantidad = 0,
  });

  final String imagen;
  final String nombre;
  final bool tiene;
  final VoidCallback onTap;
  final int cantidad;
}

/// Figurita con su nombre, o hueco apagado solo con candado.
class _FiguritaVista extends StatelessWidget {
  const _FiguritaVista({
    required this.figurita,
    required this.estilo,
    required this.tab,
  });

  final _Figurita figurita;
  final _Estilo estilo;
  final int tab;

  @override
  Widget build(BuildContext context) {
    final f = figurita;
    final forma = BorderRadius.circular(18);
    if (!f.tiene) {
      return Container(
        decoration: BoxDecoration(
          color: estilo.hueco,
          borderRadius: forma,
          border: Border.all(color: estilo.bordeHueco, width: 2),
        ),
        child: Center(
          child: Icon(Icons.lock_rounded, size: 34, color: estilo.candado),
        ),
      );
    }
    return Material(
      color: estilo.figurita(tab),
      shape: RoundedRectangleBorder(
        borderRadius: forma,
        side: BorderSide(
          color: estilo.ninos ? PlayfulColors.outline : AppColors.goldSoft,
          width: estilo.ninos ? 2.5 : 1.5,
        ),
      ),
      child: BotonServidor(
        id: 'album.figuritas.toque_x_f_cantidad',
        child: InkWell(
          borderRadius: forma,
          onTap: f.onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
                child: Column(
                  children: [
                    Expanded(child: GameImage(f.imagen)),
                    const SizedBox(height: 4),
                    Text(
                      f.nombre,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                        color: estilo.texto,
                      ),
                    ),
                  ],
                ),
              ),
              if (f.cantidad > 1)
                Align(
                  alignment: Alignment.topRight,
                  child: Container(
                    margin: const EdgeInsets.all(6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: estilo.acento(tab),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'x${f.cantidad}',
                      style: TextStyle(
                        color: estilo.sobreAcento(tab),
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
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
