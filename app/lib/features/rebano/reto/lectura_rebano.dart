import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../desafio/insignia.dart';
import '../../../core/interfaz/interfaz.dart';
import '../../../core/interfaz/boton_servidor.dart';

/// Cómo va un capítulo en el rebaño (del servidor: rebano_lectura).
class CapituloRebano {
  CapituloRebano(Map<String, dynamic> j)
    : capitulo = (j['capitulo'] as num).toInt(),
      leido = (j['leido'] as num?)?.toInt() ?? 0,
      terminaron = (j['terminaron'] as num?)?.toInt() ?? 0,
      propuesto = j['propuesto'] == true;

  final int capitulo;

  /// Cuánto lo leyó el grupo, de 0 a 100.
  final int leido;
  final int terminaron;

  /// Ya fue parte de un reto o de un reto del día de este rebaño.
  final bool propuesto;
}

/// Para el pastor: cada capítulo del libro, más verde cuanto más lo leyó su
/// rebaño, con una estrellita si ya lo propuso. Tocar uno lo elige.
class LecturaRebanoGrilla extends StatelessWidget {
  const LecturaRebanoGrilla({
    super.key,
    required this.capitulos,
    required this.miembros,
    required this.desde,
    required this.hasta,
    required this.onElegir,
  });

  final List<CapituloRebano> capitulos;
  final int miembros;
  final int desde;
  final int hasta;
  final ValueChanged<int> onElegir;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          Interfaz.t(
            'reto.lectura_rebano.lo_que_leyo_tu_rebano',
            'Lo que leyó tu rebaño',
          ),
          style: e.nombre,
        ),
        const SizedBox(height: 4),
        Text(
          Interfaz.f(
            'reto.lectura_rebano.mas_verde_mas_leido_por_tus',
            'Más verde = más leído por tus {1} ovejas. ★ = ya lo propusiste.',
            [miembros],
          ),
          style: e.suave,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final c in capitulos)
              _Celda(
                c: c,
                elegido: c.capitulo >= desde && c.capitulo <= hasta,
                onTap: () => onElegir(c.capitulo),
              ),
          ],
        ),
      ],
    );
  }
}

class _Celda extends StatelessWidget {
  const _Celda({required this.c, required this.elegido, required this.onTap});

  final CapituloRebano c;
  final bool elegido;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fondo = Color.lerp(
      Colors.white,
      AppColors.success,
      (c.leido / 100).clamp(0, 1) * 0.75,
    )!;
    return Tooltip(
      message: Interfaz.f(
        'reto.lectura_rebano.capitulo_leido_lo_terminaron',
        'Capítulo {1}: {2}% leído, {3} lo terminaron',
        [c.capitulo, c.leido, c.terminaron],
      ),
      child: BotonServidor(
        id: 'reto.lectura_rebano.toque_toque',
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fondo,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: elegido ? AppColors.gold : AppColors.goldSoft,
                width: elegido ? 3 : 1,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  '${c.capitulo}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (c.propuesto)
                  Positioned(
                    top: 1,
                    right: 3,
                    child: Text(
                      '★',
                      style: TextStyle(fontSize: 10, color: AppColors.gold),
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

/// Los [cuantos] capítulos seguidos que menos leyó el rebaño y que todavía
/// no propuso (o los menos leídos, si ya propuso todos).
(int, int)? loMenosLeido(List<CapituloRebano> caps, int cuantos) {
  if (caps.isEmpty) return null;
  final n = cuantos.clamp(1, caps.length);
  (int, int)? mejor;
  var mejorPeso = double.infinity;
  for (var i = 0; i + n <= caps.length; i++) {
    final tramo = caps.sublist(i, i + n);
    final peso =
        tramo.fold<int>(0, (s, c) => s + c.leido) / n +
        tramo.where((c) => c.propuesto).length * 100;
    if (peso < mejorPeso) {
      mejorPeso = peso;
      mejor = (tramo.first.capitulo, tramo.last.capitulo);
    }
  }
  return mejor;
}
