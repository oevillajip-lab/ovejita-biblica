import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../errores/errores.dart';
import '../theme/app_style.dart';
import '../ui/disposicion/diseno_datos.dart';
import '../ui/nav_buttons.dart';
import 'ayuda_al_entrar.dart';
import 'guias.dart';
import '../interfaz/interfaz.dart';

/// El lugar de ayuda de la pantalla (lo pone [AyudaAlEntrar]): la barra de
/// arriba lo usa para mostrar el botón «?» de esa pantalla.
class AyudaLugar extends InheritedWidget {
  const AyudaLugar({super.key, required this.clave, required super.child});

  final String clave;

  static String? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AyudaLugar>()?.clave;

  @override
  bool updateShouldNotify(AyudaLugar old) => old.clave != clave;
}

/// Botón «?» de la ayuda de un lugar. Abre la misma ayuda que sale la
/// primera vez (así nunca dicen cosas distintas). Cada tanto gira y salta, y
/// una flechita lo señala, para que se note cada vez que se entra. Cómo se
/// ve se cambia desde el contenido (guias.json → «boton»).
class BotonAyuda extends StatefulWidget {
  const BotonAyuda({super.key, required this.clave});

  final String clave;

  @override
  State<BotonAyuda> createState() => _BotonAyudaState();
}

class _BotonAyudaState extends State<BotonAyuda>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  Timer? _reloj;
  bool _hay = false;

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
  }

  Future<void> _cargar() async {
    await Guias.cargar();
    if (!mounted) return;
    setState(() => _hay = Guias.ayuda(widget.clave) != null);
    if (!_hay) return;
    // Llama la atención al entrar y después cada tanto.
    unawaited(_anim.forward(from: 0));
    _reloj = Timer.periodic(Duration(seconds: Guias.boton.cadaSegundos), (_) {
      if (mounted) unawaited(_anim.forward(from: 0));
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _anim.dispose();
    super.dispose();
  }

  Future<void> _abrir() async {
    final ayuda = Guias.ayuda(widget.clave);
    if (ayuda == null) return;
    try {
      await mostrarGuia(context, ayuda.pasos);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'boton_ayuda.abrir');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_hay) return const SizedBox.shrink();
    final estilo = Guias.boton;
    final color = DisenoDatos.colorDe(estilo.color) ?? PlayfulColors.blue;
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, boton) {
        final t = _anim.value;
        // Un giro con saltito al principio y la flechita después.
        final giro = math.sin(t * math.pi * 2) * 0.35 * (1 - t);
        final salto = -math.sin(math.min(t * 2, 1) * math.pi) * 6;
        final flecha = estilo.flecha ? math.sin(t * math.pi) : 0.0;
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            if (flecha > 0.05)
              // Debajo del botón, señalando hacia arriba: a un costado
              // tapaba el título de la pantalla.
              Positioned(
                top: 50 + math.sin(t * math.pi * 6) * 4,
                child: Opacity(
                  opacity: flecha.clamp(0, 1),
                  child: _Flecha(texto: estilo.textoFlecha, color: color),
                ),
              ),
            Transform.translate(
              offset: Offset(0, salto),
              child: Transform.rotate(angle: giro, child: boton),
            ),
          ],
        );
      },
      child: RoundIconButton(
        icon: Icons.question_mark_rounded,
        tooltip: Interfaz.t('guias.boton_ayuda.ayuda', 'Ayuda'),
        color: color,
        onPressed: _abrir,
      ),
    );
  }
}

/// «↑ ¿Ayuda?» chiquito que señala el botón desde abajo.
class _Flecha extends StatelessWidget {
  const _Flecha({required this.texto, required this.color});

  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.arrow_upward_rounded, size: 18, color: color),
          Text(
            texto,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    ),
  );
}
