part of '../achievements_screen.dart';

/// Las medallas en zigzag, unidas por un caminito.
class _Camino extends StatelessWidget {
  const _Camino({
    required this.logros,
    required this.grupo,
    required this.datos,
  });

  final List<Logro> logros;
  final LogroGrupo grupo;
  final _DatosLogro datos;

  static const _lados = [-0.6, 0.0, 0.6, 0.0];

  /// Dónde va la marca de mitad de camino (null: no va).
  ///
  /// Con menos de seis logros no se pone: el grupo es tan corto que la mitad
  /// no significa nada y el cartel solo estorba.
  int? get _mitad {
    if (!datos.pantalla.mitad || logros.length < 6) return null;
    return logros.length ~/ 2;
  }

  @override
  Widget build(BuildContext context) {
    final mitad = _mitad;
    return Column(
      children: [
        for (var i = 0; i < logros.length; i++) ...[
          if (i == mitad)
            _MitadDelCamino(
              // Hasta la mitad: cuántos de los de antes están ganados.
              hechos: logros.take(i).where((l) => l.ganado).length,
              total: i,
              datos: datos,
            ),
          _Node(
            key: datos.llaveDe(logros[i]),
            logro: logros[i],
            medallaGrupo: grupo.medalla,
            datos: datos,
            align: _lados[i % 4],
            nextAlign: i + 1 < logros.length ? _lados[(i + 1) % 4] : null,
          ),
        ],
      ],
    );
  }
}

/// Un cartelito en el medio del camino, con la línea pasando por detrás.
class _MitadDelCamino extends StatelessWidget {
  const _MitadDelCamino({
    required this.hechos,
    required this.total,
    required this.datos,
  });

  final int hechos;
  final int total;
  final _DatosLogro datos;

  @override
  Widget build(BuildContext context) {
    final completo = total > 0 && hechos >= total;
    final texto = datos.pantalla.mitadTexto.isNotEmpty
        ? datos.pantalla.mitadTexto
        : Interfaz.t(
            'achievements.achievements_screen.mitad_del_camino',
            '¡Mitad del camino!',
          );
    return SizedBox(
      height: 54,
      child: CustomPaint(
        // La línea sigue de largo: el cartel no corta el camino.
        painter: _Trail(
          from: 0,
          to: 0,
          color: datos.playful ? Colors.white : AppColors.goldSoft,
          alto: 0,
        ),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: completo
                  ? (datos.playful ? PlayfulColors.orange : AppColors.gold)
                  : Colors.white.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: datos.playful
                    ? PlayfulColors.outline
                    : AppColors.goldSoft,
                width: datos.playful ? 3 : 1.4,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.flag_rounded,
                  size: 18,
                  color: completo ? Colors.white : AppColors.gold,
                ),
                const SizedBox(width: 6),
                TextoUnaLinea(
                  texto,
                  estilo: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: completo ? Colors.white : AppColors.textSecondary,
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

class _Node extends StatelessWidget {
  const _Node({
    super.key,
    required this.logro,
    required this.medallaGrupo,
    required this.datos,
    required this.align,
    required this.nextAlign,
  });

  final Logro logro;
  final String medallaGrupo;
  final _DatosLogro datos;
  final double align;
  final double? nextAlign;

  @override
  Widget build(BuildContext context) {
    final reached = logro.ganado;
    final size = datos.pantalla.tamano;
    return SizedBox(
      height: size + 62,
      child: CustomPaint(
        painter: _Trail(
          from: align,
          to: nextAlign,
          color: datos.playful ? Colors.white : AppColors.goldSoft,
          alto: size / 2,
        ),
        child: Align(
          alignment: Alignment(align, -1),
          child: BotonServidor(
            id: 'achievements.achievements_screen.toque_achievements_achievements_sc',
            child: GestureDetector(
              onTap: () => unawaited(
                datos.explicar(context, logro, medallaGrupo: medallaGrupo),
              ),
              behavior: HitTestBehavior.opaque,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      _Medalla(
                        logro: logro,
                        medallaGrupo: medallaGrupo,
                        tamano: size,
                        playful: datos.playful,
                      ),
                      if (datos.nuevos.contains(logro.id))
                        const Positioned(
                          right: -8,
                          top: -6,
                          child: MarcaNuevo(),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Container(
                    constraints: const BoxConstraints(maxWidth: 220),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: TextoUnaLinea(
                      reached
                          ? logro.nombre
                          : '${logro.nombre} · ${logro.valor.clamp(0, logro.meta)}/${logro.meta}',
                      estilo: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: reached
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Línea punteada que une un logro con el siguiente.
class _Trail extends CustomPainter {
  _Trail({
    required this.from,
    required this.to,
    required this.color,
    required this.alto,
  });

  final double from;
  final double? to;
  final Color color;

  /// Altura del centro de la medalla.
  final double alto;

  @override
  void paint(Canvas canvas, Size size) {
    if (to == null) return;
    double x(double a) => size.width / 2 + a * size.width / 2 * 0.75;
    final start = Offset(x(from), alto);
    final end = Offset(x(to!), size.height + alto);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    const dots = 7;
    for (var i = 1; i < dots; i++) {
      final t = i / dots;
      canvas.drawCircle(Offset.lerp(start, end, t)!, 4, paint);
    }
  }

  @override
  bool shouldRepaint(_Trail old) =>
      old.from != from ||
      old.to != to ||
      old.color != color ||
      old.alto != alto;
}
