import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/errores/errores.dart';
import '../../core/theme/app_colors.dart';
import 'insignia.dart';
import '../../core/interfaz/interfaz.dart';

/// Arriba de Desafíos: si todavía no llegó al nivel para ganar perlas, o si
/// está sancionado por perder a propósito, lo explica (lo decide el
/// servidor).
class EstadoPerlas extends StatefulWidget {
  const EstadoPerlas({super.key});

  @override
  State<EstadoPerlas> createState() => _EstadoPerlasState();
}

class _EstadoPerlasState extends State<EstadoPerlas> {
  Future<Map<String, dynamic>?>? _datos;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _datos ??= _cargar();
  }

  Future<Map<String, dynamic>?> _cargar() async {
    try {
      final r = await AppScope.of(context).client
          .rpc<dynamic>('mi_estado_desafios');
      return r is Map ? Map<String, dynamic>.from(r) : null;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'estado_perlas.cargar');
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
    future: _datos,
    builder: (context, snap) {
      final d = snap.data;
      if (d == null) return const SizedBox.shrink();
      final e = EstiloDesafio.de(context);
      final hasta = DateTime.tryParse('${d['sancion_hasta']}')?.toLocal();
      final String? texto;
      final Color color;
      if (hasta != null) {
        texto = hasta.year > 9000
            ? Interfaz.t(
                'desafio.estado_perlas.por_perder_a_proposito_muchas_veces',
                'Por perder a propósito muchas veces, ya no puedes desafiar.',
              )
            : Interfaz.f(
                'desafio.estado_perlas.por_perder_a_proposito_no_puedes',
                'Por perder a propósito, no puedes desafiar hasta el {1}/{2} a las {3}:{4}.',
                [
                  hasta.day,
                  hasta.month,
                  hasta.hour.toString().padLeft(2, '0'),
                  hasta.minute.toString().padLeft(2, '0'),
                ],
              );
        color = AppColors.error;
      } else if (d['perlas_ok'] != true) {
        texto = Interfaz.f(
          'desafio.estado_perlas.llega_al_nivel_para_ganar_perlas',
          'Llega al nivel {1} para ganar perlas y entrar al ranking. Mientras tanto, puedes desafiar a tus amigos.',
          [d['nivel_perlas'] ?? 3],
        );
        color = e.acento;
      } else {
        texto = null;
        color = e.acento;
      }
      if (texto == null) return const SizedBox.shrink();
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: e.tarjeta(),
        child: Row(
          children: [
            Icon(hasta != null ? Icons.block : Icons.trending_up, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                texto,
                style: TextStyle(fontWeight: FontWeight.w700, color: e.texto),
              ),
            ),
          ],
        ),
      );
    },
  );
}
