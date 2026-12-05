import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/sound/sonidos.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/player_avatar.dart';
import 'intercambios_datos.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// «¡Intercambio hecho!»: las caritas de los dos y los objetos que se cruzan
/// en el aire (en un regalo, solo uno viaja).
Future<void> mostrarCruce(BuildContext context, Intercambio t) {
  unawaited(Sonidos.instance.tocar('ganar'));
  return showDialog<void>(
    context: context,
    builder: (_) => _Cruce(t: t),
  );
}

class _Cruce extends StatefulWidget {
  const _Cruce({required this.t});

  final Intercambio t;

  @override
  State<_Cruce> createState() => _CruceState();
}

class _CruceState extends State<_Cruce> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final playful = AppStyleData.of(context).isPlayful;
    return Dialog(
      backgroundColor: const Color(0xFFFFFBF3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              t.regalo
                  ? Interfaz.t(
                      'intercambios.cruce.regalo_entregado',
                      '¡Regalo entregado!',
                    )
                  : Interfaz.t(
                      'intercambios.cruce.intercambio_hecho',
                      '¡Intercambio hecho!',
                    ),
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 170,
              child: LayoutBuilder(
                builder: (context, box) => AnimatedBuilder(
                  animation: _a,
                  builder: (context, _) {
                    final w = box.maxWidth;
                    final v = Curves.easeInOut.transform(_a.value);
                    // Cada objeto va de un lado al otro en un arco.
                    Offset viaje(bool deIzquierda, double alto) {
                      final x0 = deIzquierda ? 50.0 : w - 50;
                      final x1 = deIzquierda ? w - 50 : 50.0;
                      return Offset(
                        x0 + (x1 - x0) * v,
                        95 - math.sin(v * math.pi) * alto,
                      );
                    }

                    Widget objeto(ObjetoIntercambio o, Offset p) => Positioned(
                      left: p.dx - 30,
                      top: p.dy - 30,
                      width: 60,
                      height: 60,
                      child: GameImage(o.imagen),
                    );
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _Cara(j: t.de, izquierda: true),
                        _Cara(j: t.para, izquierda: false),
                        objeto(t.ofrece, viaje(true, 70)),
                        if (t.pide case final p?) objeto(p, viaje(false, -40)),
                      ],
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              t.pide == null
                  ? Interfaz.f(
                      'intercambios.cruce.le_regalo_a',
                      '{1} le regaló {2} a {3}.',
                      [t.de.nombre, t.ofrece.nombre, t.para.nombre],
                    )
                  : Interfaz.f(
                      'intercambios.cruce.dio_y_dio',
                      '{1} dio {2} y {3} dio {4}.',
                      [
                        t.de.nombre,
                        t.ofrece.nombre,
                        t.para.nombre,
                        t.pide!.nombre,
                      ],
                    ),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
            BotonServidor(
              id: 'intercambios.cruce.genial',
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  Interfaz.t('intercambios.cruce.genial_2', '¡Genial!'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Cara extends StatelessWidget {
  const _Cara({required this.j, required this.izquierda});

  final Jugador j;
  final bool izquierda;

  @override
  Widget build(BuildContext context) => Positioned(
    left: izquierda ? 0 : null,
    right: izquierda ? null : 0,
    bottom: 0,
    width: 100,
    child: Column(
      children: [
        PlayerAvatar(characterId: j.personaje, colorId: j.color, size: 64),
        const SizedBox(height: 4),
        Text(
          j.nombre,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    ),
  );
}
