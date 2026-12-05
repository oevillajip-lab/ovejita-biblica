import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/errores/errores.dart';
import '../../core/ui/diseno.dart';
import '../desafio/insignia.dart';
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
        final rango = widget.rangos.de(n('rango'));
        final siguiente = widget.rangos.siguiente(n('rango'));
        final rangoMax = widget.rangos.de(n('rango_max'));
        final filas = <String>[
          '${n('activos')} miembros activos (jugaron en los últimos '
              '${n('activos_dias')} días)',
          if (siguiente != null && siguiente.miembros > n('activos'))
            '${siguiente.nombre} pide ${siguiente.miembros} activos',
          'Rango más alto: ${rangoMax?.nombre ?? rango?.nombre ?? '-'}',
          'Título más alto: ${h['titulo_max'] ?? 'Sembradores'}',
          'Récord de perlas: ${n('perlas_max')}',
          'Récord de semillas: ${n('semillas_max')}',
          'Récord de miembros: ${n('miembros_max')}',
        ];
        return Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.all(12),
          decoration: e.tarjeta(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextoUnaLinea(
                Interfaz.t(
                  'rebano.historial_rebano.historial_del_rebano',
                  'Historial del rebaño',
                ),
                estilo: e.nombre,
              ),
              const SizedBox(height: 4),
              for (final f in filas) TextoUnaLinea(f, estilo: e.suave),
            ],
          ),
        );
      },
    );
  }
}
