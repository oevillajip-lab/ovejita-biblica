// Rebaño: la escalera completa (rangos por perlas y títulos por semillas).
part of '../rebano_screen.dart';

/// Explica cómo sube un rebaño: los rangos con las perlas que pide cada uno
/// y los títulos con sus semillas. Los números vienen del servidor
/// (rebano_escalera).
Future<void> mostrarEscaleraRebano(BuildContext context, {int? perlas}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EscaleraRebano(perlas: perlas),
    );

class _EscaleraRebano extends StatefulWidget {
  const _EscaleraRebano({this.perlas});

  final int? perlas;

  @override
  State<_EscaleraRebano> createState() => _EscaleraRebanoState();
}

class _EscaleraRebanoState extends State<_EscaleraRebano> {
  Future<Object?>? _datos;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _datos ??= CopiaLocal.traer(
      AppScope.of(context),
      'rebano_escalera',
      () => AppScope.of(context).client.rpc<dynamic>('rebano_escalera'),
    ).then((c) => c?.datos);
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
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
        child: FutureBuilder<Object?>(
          future: _datos,
          builder: (context, snap) {
            final d = snap.data is Map
                ? Map<String, dynamic>.from(snap.data! as Map)
                : const <String, dynamic>{};
            final rangos = RangosRebano(d['rangos']).todos;
            final titulos = [
              for (final t in (d['titulos'] as List? ?? const []))
                Map<String, dynamic>.from(t as Map),
            ];
            return ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
              children: [
                TextoUnaLinea(
                  Interfaz.t('rebano.escalera.titulo', 'Cómo sube un rebaño'),
                  estilo: e.nombre.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 6),
                Text(
                  Interfaz.t(
                    'rebano.escalera.rangos_explicacion',
                    'Rango: las perlas que ganan los miembros en desafíos mientras están en el rebaño. Lo de antes de entrar no cuenta; si alguien se va, se restan sus perlas.',
                  ),
                  style: e.suave,
                ),
                const SizedBox(height: 10),
                for (final (i, r) in rangos.indexed)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: e.tarjeta(
                      destacar:
                          widget.perlas != null &&
                          widget.perlas! >= r.desde &&
                          (i + 1 >= rangos.length ||
                              widget.perlas! < rangos[i + 1].desde),
                    ),
                    child: Row(
                      children: [
                        EmblemaRebano(rango: r, size: 48),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextoUnaLinea(r.nombre, estilo: e.nombre),
                        ),
                        TextoUnaLinea(
                          '${_miles(r.desde)} ${Interfaz.t('rebano.escalera.perlas', 'perlas')}',
                          estilo: e.suave,
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                Text(
                  Interfaz.t(
                    'rebano.escalera.titulos_explicacion',
                    'Título: las semillas que juntan leyendo la Biblia estando en el rebaño. Si alguien se va, sus semillas dejan de contar.',
                  ),
                  style: e.suave,
                ),
                const SizedBox(height: 10),
                for (final t in titulos)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: e.tarjeta(),
                    child: Row(
                      children: [
                        // Ícono del título (contenido/…/rebanos/titulos/).
                        if (t['icono'] is String) ...[
                          Image(
                            image: Recursos.instance.imagen(
                              t['icono'] as String,
                            ),
                            width: 48,
                            height: 48,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) =>
                                const SizedBox(width: 48, height: 48),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: TextoUnaLinea(
                            '${t['nombre'] ?? ''}',
                            estilo: e.nombre,
                          ),
                        ),
                        TextoUnaLinea(
                          '${_miles((t['desde'] as num?)?.toInt() ?? 0)} ${Interfaz.t('rebano.escalera.semillas', 'semillas')}',
                          estilo: e.suave,
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 35000 → 35.000.
String _miles(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
