import 'package:material_ui/material_ui.dart';

import '../../../core/ui/game_image.dart';
import 'estilo_biblia.dart';
import 'marca.dart';
import '../../../core/interfaz/boton_servidor.dart';

/// Dibujos del juego para favorito y nota (nunca íconos genéricos).
const imagenFavorito = 'assets/juegos/premios/estrella.png';
const imagenNota = 'assets/iconos/carta.png';

/// Un versículo en su propio renglón: número destacado, texto, y el color,
/// la estrella y la nota si está marcado. Se toca para marcarlo.
class VersiculoVista extends StatelessWidget {
  const VersiculoVista({
    super.key,
    required this.numero,
    required this.texto,
    required this.tamano,
    required this.onTap,
    this.marca,
    this.destacar = false,
  });

  final int numero;
  final String texto;
  final double tamano;
  final VoidCallback onTap;
  final MarcaBiblia? marca;

  /// Recién elegido desde «Mi estudio» o «Ir a versículo»: se remarca.
  final bool destacar;

  @override
  Widget build(BuildContext context) {
    final e = EstiloBiblia.de(context);
    final color = ColorMarcador.de(marca?.color);
    final m = marca;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: color?.fondo ?? Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: destacar
              ? BorderSide(color: e.acento, width: 2)
              : BorderSide.none,
        ),
        child: BotonServidor(
          id: 'estudio.versiculo_vista.toque_toque',
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Numero(numero: numero, tamano: tamano, e: e),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      texto,
                      style: TextStyle(
                        fontSize: tamano,
                        height: 1.5,
                        color: e.texto,
                      ),
                    ),
                  ),
                  if (m != null && (m.favorito || m.nota.isNotEmpty)) ...[
                    const SizedBox(width: 6),
                    Column(
                      children: [
                        if (m.favorito)
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: GameImage(imagenFavorito),
                          ),
                        if (m.nota.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: GameImage(imagenNota),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Numero extends StatelessWidget {
  const _Numero({required this.numero, required this.tamano, required this.e});

  final int numero;
  final double tamano;
  final EstiloBiblia e;

  @override
  Widget build(BuildContext context) {
    final lado = (tamano * 1.45).clamp(24.0, 46.0);
    return Container(
      width: lado,
      height: lado,
      margin: EdgeInsets.only(top: tamano * 0.12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: e.fondoNumero,
        shape: BoxShape.circle,
        border: Border.all(color: e.borde, width: e.ninos ? 2 : 1),
      ),
      child: FittedBox(
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Text(
            '$numero',
            maxLines: 1,
            style: TextStyle(
              fontSize: tamano * 0.62,
              fontWeight: FontWeight.w800,
              color: e.textoNumero,
            ),
          ),
        ),
      ),
    );
  }
}
