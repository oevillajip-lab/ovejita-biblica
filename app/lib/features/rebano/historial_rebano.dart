import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/errores/errores.dart';
import '../../core/ui/diseno.dart';
import '../desafio/insignia.dart';
import '../desafio/perla.dart';
import '../../core/resources/recursos.dart';
import '../../core/ui/game_image.dart';
import 'reto/semilla.dart';
import 'rebano_datos.dart';
import '../../core/interfaz/interfaz.dart';

/// Historial de un rebaño (función rebano_historial): cuántos miembros
/// activos tiene hoy y, como recuerdo, lo más alto que alcanzó. El servidor
/// guarda los récords; nunca bajan.
class HistorialRebano extends StatefulWidget {
  const HistorialRebano({
    super.key,
    required this.rebanoId,
    required this.rangos,
  });

  final int rebanoId;
  final RangosRebano rangos;

  @override
  State<HistorialRebano> createState() => _HistorialRebanoState();
}

class _HistorialRebanoState extends State<HistorialRebano> {
  Future<Map<String, dynamic>?>? _datos;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _datos ??= _traer();
  }

  Future<Map<String, dynamic>?> _traer() async {
    final state = AppScope.of(context);
    try {
      final r = await state.client.rpc<dynamic>(
        'rebano_historial',
        params: {'p_rebano': widget.rebanoId},
      );
      return r is Map ? Map<String, dynamic>.from(r) : null;
    } on Object catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'historial_rebano.traer');
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    return FutureBuilder<Map<String, dynamic>?>(
      future: _datos,
      builder: (context, snap) {
        final h = snap.data;
        if (h == null) return const SizedBox.shrink();
        int n(String k) => (h[k] as num?)?.toInt() ?? 0;
        final rangoMax = widget.rangos.de(n('rango_max'));
        final iconoTitulo = h['titulo_max_icono'] as String?;
        Widget fila(Widget dibujo, String que, Widget valor) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              SizedBox(width: 44, height: 44, child: Center(child: dibujo)),
              const SizedBox(width: 12),
              Expanded(child: TextoUnaLinea(que, estilo: e.suave)),
              valor,
            ],
          ),
        );
        return Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.all(14),
          decoration: e.tarjeta(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextoUnaLinea(
                Interfaz.t(
                  'rebano.historial_rebano.titulo',
                  'Historial del rebaño',
                ),
                estilo: e.nombre,
              ),
              const SizedBox(height: 6),
              fila(
                SizedBox(
                  width: 44,
                  height: 44,
                  child: GameImage(
                    rangoMax?.emblema ?? 'assets/rebanos/rango-1.png',
                  ),
                ),
                Interfaz.t(
                  'rebano.historial_rebano.rango_mas_alto',
                  'Rango más alto',
                ),
                TextoUnaLinea(rangoMax?.nombre ?? '-', estilo: e.nombre),
              ),
              fila(
                iconoTitulo == null
                    ? const Icon(Icons.workspace_premium_rounded, size: 34)
                    : Image(
                        image: Recursos.instance.imagen(iconoTitulo),
                        width: 44,
                        height: 44,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.workspace_premium_rounded,
                          size: 34,
                        ),
                      ),
                Interfaz.t(
                  'rebano.historial_rebano.titulo_mas_alto',
                  'Título más alto',
                ),
                TextoUnaLinea(
                  '${h['titulo_max'] ?? 'Sembradores'}',
                  estilo: e.nombre,
                ),
              ),
              fila(
                const SizedBox(
                  width: 34,
                  height: 34,
                  child: GameImage(perlaImagen),
                ),
                Interfaz.t(
                  'rebano.historial_rebano.record_perlas',
                  'Récord de perlas',
                ),
                TextoUnaLinea(_miles(n('perlas_max')), estilo: e.nombre),
              ),
              fila(
                const SizedBox(
                  width: 34,
                  height: 34,
                  child: GameImage(imagenSemilla),
                ),
                Interfaz.t(
                  'rebano.historial_rebano.record_semillas',
                  'Récord de semillas',
                ),
                TextoUnaLinea(_miles(n('semillas_max')), estilo: e.nombre),
              ),
              fila(
                const Icon(Icons.groups_rounded, size: 34),
                Interfaz.t(
                  'rebano.historial_rebano.record_miembros',
                  'Récord de miembros',
                ),
                TextoUnaLinea('${n('miembros_max')}', estilo: e.nombre),
              ),
              fila(
                const Icon(Icons.directions_run_rounded, size: 34),
                '${Interfaz.t('rebano.historial_rebano.activos', 'Activos hoy')} '
                '(${n('activos_dias')} ${Interfaz.t('rebano.historial_rebano.dias', 'días')})',
                TextoUnaLinea('${n('activos')}', estilo: e.nombre),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 35000 → 35.000.
String _miles(int x) =>
    x.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
