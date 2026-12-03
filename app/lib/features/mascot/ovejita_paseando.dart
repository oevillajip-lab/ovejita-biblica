import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/ui/disposicion/diseno_datos.dart';
import 'mascot_avatar.dart';
import 'ovejas_corriendo.dart';

/// Relleno de los lugares vacíos (docs/diseno.md): si sobra alto, ovejas de
/// los juegos corren por ahí ([OvejasCorriendo]); si el servidor lo pide
/// (relleno.protagonista), es la ovejita del jugador la que pasea, con sus
/// accesorios. Si el lugar es chico o el servidor lo apaga, queda vacío.
class OvejitaPaseando extends StatefulWidget {
  const OvejitaPaseando({super.key});

  @override
  State<OvejitaPaseando> createState() => _OvejitaPaseandoState();
}

class _OvejitaPaseandoState extends State<OvejitaPaseando>
    with SingleTickerProviderStateMixin {
  late final AnimationController _paso = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  )..repeat();

  @override
  void dispose() {
    _paso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mascota = AppScope.of(context).mascot;
    return ValueListenableBuilder(
      valueListenable: DisenoDatos.instancia,
      builder: (context, diseno, _) => LayoutBuilder(
        builder: (context, box) {
          if (!diseno.ovejitaPaseando ||
              box.maxHeight < diseno.altoParaOvejita) {
            return const SizedBox.expand();
          }
          if (mascota == null || !diseno.rellenoProtagonista) {
            return const OvejasCorriendo();
          }
          final tamano = math.min(box.maxHeight * 0.8, 160.0);
          final recorrido = math.max(0.0, box.maxWidth - tamano);
          return AnimatedBuilder(
            animation: _paso,
            builder: (context, _) {
              // Va y vuelve: 0→1 a la derecha, 1→0 a la izquierda, con una
              // pausita en cada punta para mirar.
              final t = _paso.value * 2;
              final ida = t < 1;
              final f = Curves.easeInOut.transform(ida ? t : 2 - t);
              final saltito = (math.sin(_paso.value * math.pi * 24)).abs() * 4;
              return Stack(
                children: [
                  Positioned(
                    left: recorrido * f,
                    bottom: saltito,
                    child: Transform.flip(
                      flipX: !ida,
                      child: MascotAvatar(
                        characterId: mascota.characterId,
                        mood: MascotMood.playing,
                        accessories: mascota.equippedAccessories,
                        size: tamano,
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
