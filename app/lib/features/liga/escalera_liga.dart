import 'package:material_ui/material_ui.dart';

import '../../core/interfaz/interfaz.dart';
import '../../core/ui/diseno.dart';
import '../desafio/insignia.dart';
import '../desafio/liga.dart';

/// La escalera completa de la liga: cada escalón con su escudo y las perlas
/// que pide (los números vienen del servidor, ligas.umbrales). Marca dónde
/// estoy.
Future<void> mostrarEscaleraLiga(BuildContext context, {int? perlas}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _Escalera(perlas: perlas),
    );

class _Escalera extends StatelessWidget {
  const _Escalera({this.perlas});

  final int? perlas;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final mia = perlas == null ? null : Liga.dePerlas(perlas!);
    final pasos = [
      for (var p = 1; p <= Liga.ultimoPaso; p++) Liga.dePerlas(Liga.inicio(p)),
    ];
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) => Container(
        // Sin esto, al desplazar, el contenido se dibuja en las esquinas
        // redondeadas de arriba.
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          children: [
            TextoUnaLinea(
              Interfaz.t('liga.escalera.titulo', 'Cómo subir de rango'),
              estilo: e.nombre.copyWith(fontSize: 22),
            ),
            const SizedBox(height: 6),
            Text(
              Interfaz.t(
                'liga.escalera.explicacion',
                'Las perlas se ganan solo en desafíos: cada desafío que ganas te da una perla. Con perlas subes de rango. Cada rango tiene Bronce, Plata y Oro, y al final está Diamante.',
              ),
              style: e.suave,
            ),
            const SizedBox(height: 12),
            // Del más bajo al más alto.
            for (final l in pasos)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: e.tarjeta(destacar: mia?.paso == l.paso),
                child: Row(
                  children: [
                    Insignia(l, size: 48),
                    const SizedBox(width: 12),
                    Expanded(child: TextoUnaLinea(l.nombre, estilo: e.nombre)),
                    TextoUnaLinea(
                      '${_miles(Liga.inicio(l.paso))} ${Interfaz.t('liga.escalera.perlas', 'perlas')}',
                      estilo: e.suave,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 3650 → 3.650.
String _miles(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
