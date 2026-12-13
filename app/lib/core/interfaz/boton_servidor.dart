import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../destinos/destinos.dart';
import '../ui/game_dialog.dart';
import '../ui/game_image.dart';
import 'interfaz.dart';

/// Cualquier botón con un [id]: desde el servidor se puede ocultar, apagar
/// (muestra un mensaje al tocarlo), hacer que lleve a otro lugar, y cambiar
/// cómo se ve (tamaño, lugar, dibujo, latido, giro). Ver
/// [BotonServidorDatos].
class BotonServidor extends StatelessWidget {
  const BotonServidor({super.key, required this.id, required this.child});

  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      piezaServidor(context, Interfaz.boton(id), child);
}

/// Cualquier cosa que se ve (un dibujo, una tarjeta, un número...) con un
/// [id]: lo mismo que [BotonServidor]. Si el servidor no dice nada queda
/// igual y no se puede tocar; si trae «accion» o «mensaje», se vuelve
/// tocable.
class Pieza extends BotonServidor {
  const Pieza({super.key, required super.id, required super.child});
}

/// Aplica a [child] lo que manda el servidor en [d]. Con [conImagen] en
/// false no reemplaza el dibujo (lo hizo quien llama).
Widget piezaServidor(
  BuildContext context,
  BotonServidorDatos? d,
  Widget child, {
  bool conImagen = true,
}) {
  if (d == null) return child;
  if (d.oculto) return const SizedBox.shrink();
  var w = child;
  final imagen = d.imagen;
  if (conImagen && imagen != null) {
    // El dibujo nuevo ocupa el mismo lugar que el de antes.
    w = Stack(
      children: [
        Opacity(opacity: 0, child: child),
        Positioned.fill(child: GameImage(imagen)),
      ],
    );
  }
  if (d.cambiaVista) w = _Vista(datos: d, child: w);
  if (!d.tocaServidor) return w;
  // Se tapa lo de abajo: el toque lo maneja el servidor.
  return GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => unawaited(tocarServidor(context, d)),
    child: AbsorbPointer(child: w),
  );
}

/// Lo que hace una pieza apagada, con mensaje o desviada desde el servidor.
Future<void> tocarServidor(BuildContext context, BotonServidorDatos b) async {
  if (b.apagado) {
    await showGameDialog(
      context,
      title: b.titulo ?? Interfaz.t('interfaz.vuelve_pronto', 'Vuelve pronto'),
      message:
          b.mensaje ??
          Interfaz.t(
            'interfaz.no_disponible',
            'Esto no está disponible por ahora.',
          ),
    );
    return;
  }
  final mensaje = b.mensaje;
  if (mensaje != null) {
    if (b.aviso) {
      showGameToast(context, mensaje);
    } else {
      await showGameDialog(context, title: b.titulo ?? '', message: mensaje);
    }
  }
  final accion = b.accion;
  if (accion != null) await Destinos.ir(accion);
}

/// Tamaño, lugar, giro, transparencia y animaciones de una pieza. Solo
/// cambia cómo se dibuja: no corre a las demás.
class _Vista extends StatefulWidget {
  const _Vista({required this.datos, required this.child});

  final BotonServidorDatos datos;
  final Widget child;

  @override
  State<_Vista> createState() => _VistaState();
}

class _VistaState extends State<_Vista> with TickerProviderStateMixin {
  AnimationController? _latido;
  AnimationController? _giro;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(_Vista viejo) {
    super.didUpdateWidget(viejo);
    if (viejo.datos != widget.datos) _ajustar();
  }

  /// Prende o apaga las animaciones según los datos y el teléfono.
  void _ajustar() {
    final d = widget.datos;
    final mover = !MediaQuery.disableAnimationsOf(context);
    if (mover && d.latido > 0) {
      final dura = Duration(milliseconds: (d.latidoSegundos * 1000).round());
      final c = _latido ??= AnimationController(vsync: this, duration: dura);
      if (c.duration != dura) c.duration = dura;
      if (!c.isAnimating) c.repeat();
    } else {
      _latido?.dispose();
      _latido = null;
    }
    if (mover && d.girando != 0) {
      final dura = Duration(milliseconds: (d.girando.abs() * 1000).round());
      final c = _giro ??= AnimationController(vsync: this, duration: dura);
      if (c.duration != dura) c.duration = dura;
      if (!c.isAnimating) c.repeat();
    } else {
      _giro?.dispose();
      _giro = null;
    }
  }

  @override
  void dispose() {
    _latido?.dispose();
    _giro?.dispose();
    super.dispose();
  }

  Widget _dibujar(BuildContext context, Widget? hijo) {
    final d = widget.datos;
    var escala = d.escala;
    final latido = _latido;
    if (latido != null) {
      escala *= 1 + d.latido * math.sin(latido.value * math.pi).abs();
    }
    var angulo = d.girar * math.pi / 180;
    final giro = _giro;
    if (giro != null) {
      angulo += giro.value * 2 * math.pi * (d.girando < 0 ? -1 : 1);
    }
    Widget w = hijo!;
    if (d.opacidad != 1) w = Opacity(opacity: d.opacidad, child: w);
    return Transform.translate(
      offset: Offset(d.moverX, d.moverY),
      child: Transform.rotate(
        angle: angulo,
        child: Transform.scale(scale: escala, child: w),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final animaciones = [?_latido, ?_giro];
    if (animaciones.isEmpty) return _dibujar(context, widget.child);
    return AnimatedBuilder(
      animation: Listenable.merge(animaciones),
      builder: _dibujar,
      child: widget.child,
    );
  }
}
