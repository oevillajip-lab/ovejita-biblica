import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ui/disposicion/diseno_datos.dart';
import '../../core/ui/game_image.dart';
import '../../core/interfaz/interfaz.dart';

/// Relleno de los lugares vacíos: ovejas de los juegos (no la del jugador)
/// que corren de un lado al otro, saltan y a veces se paran a pastar. Qué
/// ovejas salen se cambia desde el contenido (diseno.json → relleno.ovejas).
/// Si el lugar es muy bajo, queda vacío.
class OvejasCorriendo extends StatefulWidget {
  const OvejasCorriendo({super.key});

  @override
  State<OvejasCorriendo> createState() => _OvejasCorriendoState();
}

class _Oveja {
  _Oveja(this.imagen, this.x, this.velocidad, this.fase);

  final String imagen;

  /// Posición de 0 (izquierda) a 1 (derecha).
  double x;

  /// Fracción del ancho por segundo; negativa va a la izquierda.
  double velocidad;
  final double fase;

  /// Segundos que le quedan pastando quieta.
  double pastando = 0;
}

class _OvejasCorriendoState extends State<OvejasCorriendo>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _rnd = math.Random();
  final List<_Oveja> _ovejas = [];
  Duration _antes = Duration.zero;
  double _tiempo = 0;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _armar(List<String> imagenes, int cuantas) {
    if (_ovejas.length == cuantas || imagenes.isEmpty) return;
    _ovejas
      ..clear()
      ..addAll([
        for (var i = 0; i < cuantas; i++)
          _Oveja(
            imagenes[i % imagenes.length],
            _rnd.nextDouble(),
            (0.05 + _rnd.nextDouble() * 0.08) * (_rnd.nextBool() ? 1 : -1),
            _rnd.nextDouble() * math.pi * 2,
          ),
      ]);
  }

  void _tick(Duration ahora) {
    final dt = ((ahora - _antes).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _antes = ahora;
    _tiempo += dt;
    for (final o in _ovejas) {
      if (o.pastando > 0) {
        o.pastando -= dt;
        continue;
      }
      o.x += o.velocidad * dt;
      if (o.x < 0 || o.x > 1) {
        o.x = o.x.clamp(0, 1);
        o.velocidad = -o.velocidad;
      }
      // De vez en cuando se para a comer pasto.
      if (_rnd.nextDouble() < dt * 0.08) {
        o.pastando = 1.5 + _rnd.nextDouble() * 2;
      }
    }
    if (mounted && _ovejas.isNotEmpty) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: DisenoDatos.instancia,
      builder: (context, diseno, _) => LayoutBuilder(
        builder: (context, box) {
          if (box.maxHeight < 56 || !box.maxWidth.isFinite) {
            return const SizedBox.expand();
          }
          final tamano = math.min(box.maxHeight * 0.75, 96.0);
          _armar(
            diseno.rellenoOvejas,
            (box.maxWidth / (tamano * 1.6)).floor().clamp(1, 5),
          );
          final recorrido = math.max(0.0, box.maxWidth - tamano);
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              for (final o in _ovejas)
                Positioned(
                  left: recorrido * o.x,
                  bottom: o.pastando > 0
                      ? 0
                      : (math.sin(_tiempo * 9 + o.fase)).abs() * tamano * 0.18,
                  width: tamano,
                  height: tamano,
                  child: Transform.rotate(
                    // Pastando, baja la cabeza; corriendo, se balancea.
                    angle: o.pastando > 0
                        ? 0.12 * (o.velocidad > 0 ? 1 : -1)
                        : math.sin(_tiempo * 9 + o.fase) * 0.05,
                    child: Transform.flip(
                      // Los dibujos miran a la izquierda.
                      flipX: o.velocidad > 0,
                      child: GameImage(
                        o.imagen,
                        semanticLabel: Interfaz.t(
                          'mascot.ovejas_corriendo.oveja_del_rebano',
                          'Oveja del rebaño',
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
