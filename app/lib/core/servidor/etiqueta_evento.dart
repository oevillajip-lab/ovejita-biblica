import 'package:material_ui/material_ui.dart';

import '../theme/app_style.dart';
import '../ui/game_image.dart';
import 'eventos.dart';
import '../interfaz/interfaz.dart';
import '../ui/app_background.dart';

/// Dibujo de premio que gira detrás del «×3» si el evento no trae uno.
const imagenPremioEvento = 'assets/juegos/premios/estrella.png';

/// Etiqueta de evento para un juego: el «×3» con un dibujo girando detrás
/// (premio extra) o «Maratón». No ocupa lugar si no hay evento.
class EtiquetaEvento extends StatelessWidget {
  const EtiquetaEvento({super.key, required this.juego, this.tamano = 40});

  final String juego;
  final double tamano;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: EventosServidor.instancia,
    builder: (context, _) {
      final ev = EventosServidor.instancia;
      final premio = ev.premioDe(juego);
      if (premio != null) {
        return _Girando(
          imagen: premio.imagen ?? imagenPremioEvento,
          texto: premio.etiqueta,
          tamano: tamano,
        );
      }
      if (ev.maratonDe(juego) != null) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: PlayfulColors.red,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: PlayfulColors.outline, width: 2),
          ),
          child: Text(
            Interfaz.t('servidor.etiqueta_evento.maraton', 'Maratón'),
            maxLines: 1,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              shadows: Halo.sin,
            ),
          ),
        );
      }
      return const SizedBox.shrink();
    },
  );
}

class _Girando extends StatefulWidget {
  const _Girando({
    required this.imagen,
    required this.texto,
    required this.tamano,
  });

  final String imagen;
  final String texto;
  final double tamano;

  @override
  State<_Girando> createState() => _GirandoState();
}

class _GirandoState extends State<_Girando>
    with SingleTickerProviderStateMixin {
  late final _giro = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();

  @override
  void dispose() {
    _giro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: Interfaz.f('servidor.etiqueta_evento.premio', 'Premio {1}', [
      widget.texto,
    ]),
    child: SizedBox(
      width: widget.tamano,
      height: widget.tamano,
      child: Stack(
        alignment: Alignment.center,
        children: [
          RotationTransition(turns: _giro, child: GameImage(widget.imagen)),
          FittedBox(
            child: Padding(
              padding: EdgeInsets.all(widget.tamano * 0.18),
              child: Text(
                widget.texto,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  shadows: [
                    Shadow(color: PlayfulColors.outline, blurRadius: 3),
                    Shadow(color: PlayfulColors.outline, offset: Offset(1, 1)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
