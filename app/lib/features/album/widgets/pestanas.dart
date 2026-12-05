// Álbum: pestañas, pie y encabezado.
part of '../album_screen.dart';

/// Botón de pestaña con su contador, como los botones del juego.
class _BotonPestana extends StatelessWidget {
  const _BotonPestana({
    required this.nombre,
    required this.cuenta,
    required this.elegida,
    required this.estilo,
    required this.indice,
    required this.onTap,
  });

  final String nombre;
  final String? cuenta;
  final bool elegida;
  final _Estilo estilo;
  final int indice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fondo = elegida ? estilo.acento(indice) : estilo.hoja;
    final letra = elegida ? estilo.sobreAcento(indice) : estilo.texto;
    return Material(
      color: fondo,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: estilo.ninos
              ? PlayfulColors.outline
              : (elegida ? AppColors.gold : AppColors.goldSoft),
          width: estilo.ninos ? 2.5 : 1.5,
        ),
      ),
      child: BotonServidor(
        id: 'album.pestanas.toque_toque',
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: SizedBox(
            height: 58,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      nombre,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: letra,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  // Segundo renglón siempre: el contador, o un ícono si la
                  // pestaña no cuenta nada (así todas quedan parejas).
                  SizedBox(
                    height: 18,
                    child: cuenta != null
                        ? Text(
                            cuenta!,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: letra,
                            ),
                          )
                        : Icon(Icons.bar_chart_rounded, size: 18, color: letra),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Anterior · Página n de N · Siguiente.
class _Pie extends StatelessWidget {
  const _Pie({
    required this.pagina,
    required this.total,
    required this.color,
    required this.textoSuave,
    required this.onIr,
  });

  final int pagina;
  final int total;
  final Color color;
  final Color textoSuave;
  final ValueChanged<int> onIr;

  @override
  Widget build(BuildContext context) {
    Widget boton(
      IconData icon,
      String texto,
      int? destino, {
      bool alFinal = false,
    }) {
      final activo = destino != null;
      final tono = activo ? color : const Color(0xFFCFC9BD);
      final partes = [
        Icon(icon, color: tono),
        Text(
          texto,
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 15,
            color: tono,
          ),
        ),
      ];
      return BotonServidor(
        id: 'album.pestanas.boton',
        child: TextButton(
          onPressed: activo ? () => onIr(destino) : null,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: alFinal ? partes.reversed.toList() : partes,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
      child: Row(
        children: [
          boton(
            Icons.chevron_left_rounded,
            Interfaz.t('album.pestanas.anterior', 'Anterior'),
            pagina > 0 ? pagina - 1 : null,
          ),
          Expanded(
            child: Text(
              total <= 1
                  ? ''
                  : Interfaz.f(
                      'album.pestanas.pagina_de',
                      'Página {1} de {2}',
                      [pagina + 1, total],
                    ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: FondoEscena.oscuroEn(context)
                    ? TextoFondo.suave(context)
                    : textoSuave,
              ),
            ),
          ),
          boton(
            Icons.chevron_right_rounded,
            Interfaz.t('album.pestanas.siguiente', 'Siguiente'),
            pagina < total - 1 ? pagina + 1 : null,
            alFinal: true,
          ),
        ],
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado({
    required this.titulo,
    required this.cuenta,
    required this.estilo,
    required this.tab,
  });

  final String titulo;
  final String cuenta;
  final _Estilo estilo;
  final int tab;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              titulo,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: TextoFondo.fuerte(context),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: estilo.acento(tab),
              borderRadius: BorderRadius.circular(14),
              border: estilo.ninos
                  ? Border.all(color: PlayfulColors.outline, width: 2)
                  : null,
            ),
            child: Text(
              cuenta,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: estilo.sobreAcento(tab),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
