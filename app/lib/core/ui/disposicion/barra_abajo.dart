import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_style.dart';
import '../../interfaz/boton_servidor.dart';
import '../diseno.dart';
import '../game_image.dart';
import '../globo_aviso.dart';
import 'diseno_datos.dart';

/// Un botón de la barra de abajo.
@immutable
class BotonBarra {
  const BotonBarra({
    required this.titulo,
    required this.icono,
    required this.color,
    required this.alTocar,
    this.id,
    this.globo = 0,
    this.destacado = false,
    this.soloDibujo = false,
  });

  /// Nombre del botón (se lee en voz alta aunque no se muestre).
  final String titulo;

  /// Nombre del botón para el servidor: es la pieza `inicio.barra.<id>`.
  final String? id;

  /// El dibujo (ícono o imagen del contenido), ya del tamaño que va.
  final Widget icono;

  /// Color del botón destacado en niños.
  final Color color;
  final VoidCallback alTocar;

  /// Numerito rojo (pendientes).
  final int globo;

  /// El del medio («¡A jugar!»): más grande, levantado, late y tiene un aro
  /// que gira.
  final bool destacado;

  /// El dibujo ya trae el nombre escrito: no va el texto debajo.
  final bool soloDibujo;
}

/// Barra fija de abajo, como en los juegos: siempre a mano, del mismo alto
/// en todos los teléfonos. Los títulos van todos del mismo tamaño. La base,
/// los tamaños y las animaciones los manda el servidor ([BarraEstilo]).
class BarraAbajo extends StatelessWidget {
  const BarraAbajo({
    super.key,
    required this.botones,
    this.estilo = const BarraEstilo(),
  });

  final List<BotonBarra> botones;
  final BarraEstilo estilo;

  @override
  Widget build(BuildContext context) {
    final ninos = AppStyleData.of(context).isPlayful;
    final abajo = MediaQuery.paddingOf(context).bottom;
    final fondo = estilo.fondo;
    final fila = LayoutBuilder(
      builder: (context, box) {
        final ancho = box.maxWidth / botones.length - 8;
        return TamanoComun(
          tamano: Diseno.tamanoParaTodos(
            textos: [
              for (final b in botones)
                if (!b.soloDibujo) b.titulo,
            ],
            estilo: _estilo(ninos, false),
            ancho: ancho,
            escala: MediaQuery.textScalerOf(context),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, b) in botones.indexed)
                Expanded(
                  child: _Boton(b, ninos: ninos, estilo: estilo, orden: i),
                ),
            ],
          ),
        );
      },
    );
    final relleno = EdgeInsets.fromLTRB(6, 6, 6, 8 + abajo);
    final bloque = estilo.bloque;
    if (bloque != null) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          // La franja de bloques: toda la barra o solo abajo, con los
          // botones mitad afuera.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            top: estilo.bloqueAlto == null ? 0 : null,
            height: estilo.bloqueAlto == null
                ? null
                : estilo.bloqueAlto! + abajo,
            child: BaseDeBloques(
              bloque: bloque,
              proporcion: estilo.proporcion,
              filas: estilo.bloqueAlto == null
                  ? estilo.filas
                  : estilo.bloqueFilas,
            ),
          ),
          Padding(padding: relleno, child: fila),
        ],
      );
    }
    if (fondo != null) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: GameImage(fondo, fit: BoxFit.fill)),
          Padding(padding: relleno, child: fila),
        ],
      );
    }
    return Container(
      padding: relleno,
      decoration: BoxDecoration(
        color: ninos ? PlayfulColors.outline : Colors.white,
        border: ninos
            ? null
            : Border(top: BorderSide(color: AppColors.apagado)),
      ),
      child: fila,
    );
  }

  static TextStyle _estilo(bool ninos, bool destacado) => TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w800,
    color: ninos
        ? Colors.white
        : (destacado ? AppColors.textPrimary : AppColors.textSecondary),
  );
}

/// La base de la barra: bloques del juego uno al lado del otro, sin
/// estirarlos. Entra la cantidad justa para llenar el ancho y cada uno se
/// ajusta apenas para que queden pegados, sin huecos.
class BaseDeBloques extends StatelessWidget {
  const BaseDeBloques({
    super.key,
    required this.bloque,
    this.proporcion = 2.14,
    this.filas = 1,
  });

  final String bloque;

  /// Ancho dividido alto del dibujo del bloque.
  final double proporcion;
  final int filas;

  /// Cuántos bloques van por fila para llenar [ancho] con bloques de [alto].
  static int cuantos(double ancho, double alto, double proporcion) {
    if (alto <= 0 || ancho <= 0) return 1;
    return math.max(1, (ancho / (alto * proporcion)).round());
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final alto = box.maxHeight / filas;
        final n = cuantos(box.maxWidth, alto, proporcion);
        final ancho = box.maxWidth / n;
        return Column(
          children: [
            for (var f = 0; f < filas; f++)
              Row(
                children: [
                  for (var i = 0; i < n; i++)
                    SizedBox(
                      width: ancho,
                      height: alto,
                      child: GameImage(bloque, fit: BoxFit.fill),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

/// Un botón: al apretarlo se achica y rebota al soltarlo.
class _Boton extends StatefulWidget {
  const _Boton(
    this.b, {
    required this.ninos,
    required this.estilo,
    required this.orden,
  });

  final BotonBarra b;
  final bool ninos;
  final BarraEstilo estilo;

  /// Lugar en la barra: cada botón late a su tiempo, no todos juntos.
  final int orden;

  @override
  State<_Boton> createState() => _BotonState();
}

class _BotonState extends State<_Boton> {
  bool _apretado = false;

  void _apretar(bool si) {
    if (_apretado != si) setState(() => _apretado = si);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.b;
    final dibujo = Stack(
      clipBehavior: Clip.none,
      children: [
        b.destacado
            ? _Vivo(estilo: widget.estilo, child: b.icono)
            : widget.estilo.latidoTodos
            ? _Latido(
                desfase: widget.orden * 0.23,
                fuerza: widget.estilo.fuerzaTodos,
                child: b.icono,
              )
            : b.icono,
        Positioned(right: -10, top: -6, child: GloboAviso(b.globo, alto: 18)),
      ],
    );
    final contenido = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        dibujo,
        if (!b.soloDibujo) ...[
          const SizedBox(height: 2),
          TextoUnaLinea(
            b.titulo,
            estilo: BarraAbajo._estilo(widget.ninos, b.destacado),
          ),
        ],
      ],
    );
    final Widget cara;
    if (b.destacado && b.soloDibujo) {
      // El dibujo de «¡A jugar!» ya es el botón: solo se levanta.
      cara = Transform.translate(
        offset: Offset(
          0,
          -widget.estilo.altoJugar * widget.estilo.levantarJugar,
        ),
        child: contenido,
      );
    } else if (b.destacado) {
      cara = Transform.translate(
        offset: const Offset(0, -12),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: widget.ninos ? b.color : null,
            gradient: widget.ninos ? null : AppColors.oroPulido,
            borderRadius: BorderRadius.circular(20),
            border: widget.ninos
                ? Border.all(color: PlayfulColors.outline, width: 3)
                : null,
            boxShadow: [
              BoxShadow(
                color: widget.ninos
                    ? PlayfulColors.outline
                    : AppColors.gold.withValues(alpha: 0.35),
                offset: const Offset(0, 4),
                blurRadius: widget.ninos ? 0 : 12,
              ),
            ],
          ),
          child: contenido,
        ),
      );
    } else {
      cara = Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: contenido,
      );
    }
    final quieto = MediaQuery.disableAnimationsOf(context);
    final boton = Semantics(
      button: true,
      label: b.titulo,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _apretar(true),
        onTapUp: (_) => _apretar(false),
        onTapCancel: () => _apretar(false),
        onTap: b.alTocar,
        child: AnimatedScale(
          scale: _apretado && !quieto ? 0.86 : 1,
          duration: Duration(milliseconds: _apretado ? 90 : 420),
          curve: _apretado ? Curves.easeOut : Curves.elasticOut,
          child: cara,
        ),
      ),
    );
    final id = b.id;
    return id == null ? boton : Pieza(id: 'inicio.barra.$id', child: boton);
  }
}

/// Un latido suave para los botones de la barra; [desfase] (de 0 a 1) hace
/// que cada uno lata a su tiempo.
class _Latido extends StatefulWidget {
  const _Latido({
    required this.desfase,
    required this.fuerza,
    required this.child,
  });

  final double desfase;

  /// Cuánto crece al latir (0,035 = 3,5 %).
  final double fuerza;
  final Widget child;

  @override
  State<_Latido> createState() => _LatidoState();
}

class _LatidoState extends State<_Latido> with SingleTickerProviderStateMixin {
  late final AnimationController _reloj = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mover = !MediaQuery.disableAnimationsOf(context);
    if (mover && !_reloj.isAnimating) {
      _reloj.value = widget.desfase % 1;
      _reloj.repeat();
    } else if (!mover && _reloj.isAnimating) {
      _reloj.stop();
    }
  }

  @override
  void dispose() {
    _reloj.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_reloj.isAnimating) return widget.child;
    return AnimatedBuilder(
      animation: _reloj,
      child: widget.child,
      builder: (context, hijo) => Transform.scale(
        scale: 1 + widget.fuerza * math.sin(_reloj.value * 2 * math.pi).abs(),
        child: hijo,
      ),
    );
  }
}

/// «¡A jugar!»: late despacito y un aro de luz gira a su alrededor.
class _Vivo extends StatefulWidget {
  const _Vivo({required this.estilo, required this.child});

  final BarraEstilo estilo;
  final Widget child;

  @override
  State<_Vivo> createState() => _VivoState();
}

class _VivoState extends State<_Vivo> with SingleTickerProviderStateMixin {
  late final AnimationController _reloj = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mover =
        !MediaQuery.disableAnimationsOf(context) &&
        (widget.estilo.latido || widget.estilo.aro);
    if (mover && !_reloj.isAnimating) {
      _reloj.repeat();
    } else if (!mover && _reloj.isAnimating) {
      _reloj.stop();
    }
  }

  @override
  void dispose() {
    _reloj.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_reloj.isAnimating) return widget.child;
    final lado = widget.estilo.altoJugar * 1.35;
    return AnimatedBuilder(
      animation: _reloj,
      child: widget.child,
      builder: (context, hijo) {
        final t = _reloj.value;
        // Dos latidos por vuelta, suaves.
        final latido = widget.estilo.latido
            ? 1 + widget.estilo.fuerzaJugar * math.sin(t * 4 * math.pi).abs()
            : 1.0;
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (widget.estilo.aro)
              Positioned(
                child: IgnorePointer(
                  child: Transform.rotate(
                    angle: t * 2 * math.pi,
                    child: CustomPaint(
                      size: Size.square(lado),
                      painter: const _Aro(),
                    ),
                  ),
                ),
              ),
            Transform.scale(scale: latido, child: hijo),
          ],
        );
      },
    );
  }
}

/// Tres trazos dorados con brillo, como un aro de luz.
class _Aro extends CustomPainter {
  const _Aro();

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    final radio = size.shortestSide / 2 - 3;
    final caja = Rect.fromCircle(center: centro, radius: radio);
    final brillo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFFE08A).withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    final trazo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        colors: [Color(0x00FFD54F), Color(0xFFFFD54F), Colors.white],
        stops: [0, 0.7, 1],
      ).createShader(caja);
    const tramo = 2 * math.pi / 3;
    for (var i = 0; i < 3; i++) {
      final desde = i * tramo;
      canvas.drawArc(caja, desde, tramo * 0.62, false, brillo);
      canvas.drawArc(caja, desde, tramo * 0.62, false, trazo);
    }
  }

  @override
  bool shouldRepaint(_Aro viejo) => false;
}
