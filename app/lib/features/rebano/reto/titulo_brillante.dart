import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/resources/recursos.dart';
import '../../../core/ui/game_image.dart';

/// El título del rebaño por sus semillas (Sembradores → Fieles), que brilla
/// más cuanto más alto: gris quieto, verde y azul titilando, violeta con
/// destellos y dorado con estrellitas.
class TituloBrillante extends StatefulWidget {
  const TituloBrillante({
    super.key,
    required this.nombre,
    required this.color,
    this.tamano = 15,
    this.icono,
  });

  final String nombre;

  /// gris, verde, azul, violeta o dorado (del servidor).
  final String color;
  final double tamano;

  /// Ícono del título (imagen de contenido, del servidor). Mientras no esté
  /// subida se ve una hojita del color del título.
  final String? icono;

  @override
  State<TituloBrillante> createState() => _TituloBrillanteState();
}

class _TituloBrillanteState extends State<TituloBrillante>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  static const _colores = <String, Color>{
    'gris': Color(0xFF8A8F98),
    'verde': Color(0xFF2E9E4F),
    'azul': Color(0xFF2F7DE1),
    'violeta': Color(0xFF8E44D9),
    'dorado': Color(0xFFD4A017),
  };

  bool get _brilla => widget.color != 'gris';

  @override
  void initState() {
    super.initState();
    if (_brilla) _anim.repeat(reverse: true);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lado = widget.tamano * 1.6;
    final icono = widget.icono;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: lado,
          child: icono != null && Recursos.instance.existe(icono)
              ? GameImage(icono)
              : Icon(
                  Icons.spa_rounded,
                  size: lado * 0.85,
                  color: _colores[widget.color] ?? _colores['gris'],
                ),
        ),
        SizedBox(width: widget.tamano * 0.3),
        Flexible(child: _titulo(context)),
      ],
    );
  }

  Widget _titulo(BuildContext context) {
    final base = _colores[widget.color] ?? _colores['gris']!;
    final dorado = widget.color == 'dorado';
    final destellos = widget.color == 'violeta' || dorado;
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final t = _brilla ? _anim.value : 0.0;
        final texto = Text(
          widget.nombre,
          style: TextStyle(
            fontSize: widget.tamano,
            fontWeight: FontWeight.w900,
            color: Color.lerp(base, Colors.white, t * 0.35),
            shadows: _brilla
                ? [
                    Shadow(
                      color: base.withValues(alpha: 0.35 + t * 0.5),
                      blurRadius: 6 + t * 10,
                    ),
                  ]
                : null,
          ),
        );
        if (!destellos) return texto;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Estrella(fase: t, color: base, tamano: widget.tamano * 0.8),
            const SizedBox(width: 4),
            texto,
            const SizedBox(width: 4),
            _Estrella(fase: 1 - t, color: base, tamano: widget.tamano * 0.8),
            if (dorado) ...[
              const SizedBox(width: 2),
              _Estrella(fase: t, color: base, tamano: widget.tamano * 0.55),
            ],
          ],
        );
      },
    );
  }
}

/// Una estrellita que crece y se achica.
class _Estrella extends StatelessWidget {
  const _Estrella({
    required this.fase,
    required this.color,
    required this.tamano,
  });

  final double fase;
  final Color color;
  final double tamano;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: fase * math.pi / 4,
    child: Icon(
      Icons.auto_awesome,
      size: tamano * (0.7 + fase * 0.5),
      color: color.withValues(alpha: 0.5 + fase * 0.5),
    ),
  );
}
