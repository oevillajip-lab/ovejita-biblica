import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/game_image.dart';
import 'medallas_ventana.dart';
import '../../core/ui/app_background.dart';

/// El íconito de las medallas, al lado de la ovejita. Late para que se note
/// que hay algo ahí. No se pone ni se elige: se toca y se ven. Aparece solo
/// si ganó alguna, también en el perfil de otro jugador.
class BotonMedallas extends StatefulWidget {
  const BotonMedallas({
    super.key,
    required this.medallas,
    required this.lado,
    this.nombreDueno,
  });

  final List<Accessory> medallas;

  /// Ancho y alto del íconito.
  final double lado;

  /// Nombre del jugador si no es la ovejita propia.
  final String? nombreDueno;

  @override
  State<BotonMedallas> createState() => _BotonMedallasState();
}

class _BotonMedallasState extends State<BotonMedallas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _latido = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _latido.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final lado = widget.lado;
    final cuantas = widget.medallas.length;
    return Semantics(
      button: true,
      label: Interfaz.f('mascot.boton_medallas.medallas', 'Medallas: {1}', [
        cuantas,
      ]),
      child: BotonServidor(
        id: 'mascot.boton_medallas.ver',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => unawaited(
            abrirMedallas(
              context,
              medallas: widget.medallas,
              dueno: widget.nombreDueno,
            ),
          ),
          child: ScaleTransition(
            scale: Tween<double>(begin: 1, end: 1.1).animate(
              CurvedAnimation(parent: _latido, curve: Curves.easeInOut),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  // Mismo redondel que el íconito del estante.
                  child: Container(
                    padding: EdgeInsets.all(lado * 0.1),
                    decoration: BoxDecoration(
                      color: playful ? PlayfulColors.yellow : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: playful
                            ? PlayfulColors.outline
                            : AppColors.goldSoft,
                        width: playful ? 3 : 1,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33000000),
                          blurRadius: 6,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    // La última ganada es la que se asoma.
                    child: GameImage(
                      widget.medallas.last.icono,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
                Positioned(
                  right: -4,
                  top: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: PlayfulColors.orange,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: Text(
                      '$cuantas',
                      style: const TextStyle(
                        color: Colors.white,
                        shadows: Halo.sin,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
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
