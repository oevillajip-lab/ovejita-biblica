import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/sound/sonidos.dart';
import '../../core/sound/vibrar.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/numeros.dart';
import '../../core/ui/scene_text.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/ui/app_background.dart';

/// Dibujos de la perla y la concha (en contenido/recursos/assets/perlas/:
/// se cambian sin compilar).
const perlaImagen = 'assets/perlas/perla.png';
const _conchaCerrada = 'assets/perlas/concha-cerrada.png';
const _conchaAbierta = 'assets/perlas/concha-abierta.png';

/// La perla con un número al lado: «(perla) 12».
class PerlaCuenta extends StatelessWidget {
  const PerlaCuenta(this.cantidad, {super.key, this.size = 22, this.color});

  final int cantidad;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        width: size,
        height: size,
        child: GameImage(
          perlaImagen,
          semanticLabel: Interfaz.t('desafio.perla.perlas', 'Perlas'),
        ),
      ),
      SizedBox(width: size * 0.25),
      // Números grandes se abrevian («20 mil») y, si igual no entra, se
      // achica: nunca tapa al texto de al lado.
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            numeroCorto(cantidad),
            maxLines: 1,
            style: TextStyle(
              fontSize: size * 0.8,
              fontWeight: FontWeight.w900,
              color: color ?? AppColors.textPrimary,
            ),
          ),
        ),
      ),
    ],
  );
}

/// Se ganó una perla: la concha cae, tiembla y se abre; de adentro sube la
/// perla con estrellitas y se avisa que es valiosa.
Future<void> mostrarPerlaGanada(BuildContext context) =>
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0xD9000000),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, _, _) => const _PerlaGanada(),
    );

class _PerlaGanada extends StatefulWidget {
  const _PerlaGanada();

  @override
  State<_PerlaGanada> createState() => _PerlaGanadaState();
}

class _PerlaGanadaState extends State<_PerlaGanada>
    with TickerProviderStateMixin {
  /// Toda la escena dura 2,6 s; después las estrellitas siguen titilando.
  static const _largo = 2.6;
  late final AnimationController _escena = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  late final AnimationController _titilar = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();
  final _hecho = <String>{};

  @override
  void initState() {
    super.initState();
    _escena.addListener(_momentos);
    unawaited(_escena.forward());
  }

  @override
  void dispose() {
    _escena.dispose();
    _titilar.dispose();
    super.dispose();
  }

  double get _t => _escena.value * _largo;

  /// Sonidos y vibración en su momento (una sola vez cada uno).
  void _momentos() {
    void una(String clave, double desde, void Function() hacer) {
      if (_t >= desde && _hecho.add(clave)) hacer();
    }

    una('concha', 0.3, () => unawaited(Sonidos.instance.tocar('concha')));
    una('vibrar', 0.6, Vibrar.golpe);
    una('abrir', 1.15, Vibrar.fuerte);
    una('wow', 1.25, () => unawaited(Sonidos.instance.tocar('perla-wow')));
    una('brillo', 1.4, () => unawaited(Sonidos.instance.tocar('perla-brillo')));
  }

  static double _tramo(double t, double desde, double hasta) =>
      ((t - desde) / (hasta - desde)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final ancho = math.min(MediaQuery.sizeOf(context).width, 420.0);
    final concha = ancho * 0.5;
    final perla = ancho * 0.3;
    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: AnimatedBuilder(
          animation: Listenable.merge([_escena, _titilar]),
          builder: (context, _) {
            final t = _t;
            // Caída con rebote y temblor antes de abrirse.
            final caida = Curves.bounceOut.transform(_tramo(t, 0, 0.55));
            final temblor = t > 0.55 && t < 1.15
                ? math.sin(t * 70) * 0.09 * (1 - _tramo(t, 0.55, 1.15))
                : 0.0;
            final abierta = t >= 1.15;
            final estiron = abierta
                ? 1 +
                      0.18 *
                          (1 - Curves.easeOut.transform(_tramo(t, 1.15, 1.4)))
                : 1.0;
            // La perla sube de la concha y se agranda.
            final sube = Curves.easeOutBack.transform(_tramo(t, 1.25, 1.95));
            final textos = _tramo(t, 1.9, 2.4);
            return SizedBox(
              width: ancho,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: ancho,
                    height: concha + perla * 1.3,
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      clipBehavior: Clip.none,
                      children: [
                        if (t > 1.3)
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _Estrellitas(
                                salida: _tramo(t, 1.3, 2.2),
                                titila: _titilar.value,
                                centro: Offset(
                                  ancho / 2,
                                  concha +
                                      perla * 1.3 -
                                      concha * 0.5 -
                                      perla * 0.9 * sube,
                                ),
                                radio: perla * 0.9,
                              ),
                            ),
                          ),
                        Transform.translate(
                          offset: Offset(0, -(1 - caida) * 420),
                          child: Transform.rotate(
                            angle: temblor,
                            child: Transform.scale(
                              scale: estiron,
                              child: SizedBox(
                                width: concha,
                                height: concha,
                                child: GameImage(
                                  abierta ? _conchaAbierta : _conchaCerrada,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (t >= 1.25)
                          Positioned(
                            bottom: concha * 0.42 + perla * 0.9 * sube,
                            child: Transform.scale(
                              scale: 0.25 + 0.75 * sube,
                              child: SizedBox(
                                width: perla,
                                height: perla,
                                child: const GameImage(perlaImagen),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Opacity(
                    opacity: textos,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        children: [
                          SceneText(
                            Interfaz.t(
                              'desafio.perla.ganaste_una_perla',
                              '¡Ganaste una perla!',
                            ),
                            fontSize: 30,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            Interfaz.t(
                              'desafio.perla.cuidala_las_perlas_son_escasas_y',
                              'Cuídala: las perlas son escasas y solo se ganan en desafíos.',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              height: 1.3,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              shadows: Halo.sin,
                            ),
                          ),
                          const SizedBox(height: 20),
                          AppButton(
                            id: 'desafio.perla.genial',
                            label: Interfaz.t(
                              'desafio.perla.genial_2',
                              '¡Genial!',
                            ),
                            color: PlayfulColors.green,
                            onPressed: textos >= 1
                                ? () => Navigator.of(context).pop()
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Estrellitas de cuatro puntas que salen de la perla y siguen titilando.
class _Estrellitas extends CustomPainter {
  _Estrellitas({
    required this.salida,
    required this.titila,
    required this.centro,
    required this.radio,
  });

  /// 0 a 1: qué tanto se alejaron de la perla.
  final double salida;

  /// 0 a 1, en bucle.
  final double titila;
  final Offset centro;
  final double radio;

  static const _cantidad = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final dorado = Paint()..color = const Color(0xFFFFD54F);
    final blanco = Paint()..color = Colors.white;
    for (var i = 0; i < _cantidad; i++) {
      final ang = i / _cantidad * 2 * math.pi + (i.isEven ? 0.2 : -0.1);
      final lejos =
          radio * (0.7 + (i % 3) * 0.25) +
          radio * 0.8 * Curves.easeOut.transform(salida);
      final fase = (titila + i / _cantidad) % 1;
      final brillo = 0.55 + 0.45 * math.sin(fase * 2 * math.pi);
      final tam = radio * (i % 3 == 0 ? 0.2 : 0.13) * brillo * salida;
      if (tam <= 0.5) continue;
      final c = centro + Offset(math.cos(ang), math.sin(ang)) * lejos;
      _estrella(canvas, c, tam, i.isEven ? dorado : blanco);
    }
  }

  void _estrella(Canvas canvas, Offset c, double r, Paint p) {
    final camino = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(camino, p);
  }

  @override
  bool shouldRepaint(_Estrellitas old) =>
      old.salida != salida ||
      old.titila != titila ||
      old.centro != centro ||
      old.radio != radio;
}

const _avisoVisto = 'perlas_aviso_visto_v1';

/// La primera vez que se entra a Desafíos: las perlas solo se ganan acá y
/// son valiosas.
Future<void> avisoPerlasPrimeraVez(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(_avisoVisto) ?? false) return;
  if (!context.mounted) return;
  await showGameDialog(
    context,
    title: Interfaz.t(
      'desafio.perla.las_perlas_valen_mucho',
      'Las perlas valen mucho',
    ),
    message: Interfaz.t(
      'desafio.perla.solo_se_ganan_aqui_en_los_de',
      'Solo se ganan aquí, en los desafíos. Con ellas subes en el ranking y en tu liga, y suman para tu rebaño. ¡Cuídalas!',
    ),
    picture: const SizedBox(
      width: 72,
      height: 72,
      child: GameImage(perlaImagen),
    ),
    confirmLabel: Interfaz.t('desafio.perla.a_desafiar', '¡A desafiar!'),
  );
  await prefs.setBool(_avisoVisto, true);
}
