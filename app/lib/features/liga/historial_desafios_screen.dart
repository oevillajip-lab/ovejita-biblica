import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/errores/errores.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/nav_buttons.dart';
import '../desafio/desafio_repository.dart';
import '../desafio/desafios_panel.dart';
import '../desafio/insignia.dart';
import '../desafio/resultado_screen.dart';

/// Todos mis desafíos jugados, por período (sin lista infinita): últimos
/// 30 días, este año o todos (hasta los 300 más nuevos). Del servidor
/// (desafio_historial).
class HistorialDesafiosScreen extends StatefulWidget {
  const HistorialDesafiosScreen({super.key});

  @override
  State<HistorialDesafiosScreen> createState() =>
      _HistorialDesafiosScreenState();
}

class _HistorialDesafiosScreenState extends State<HistorialDesafiosScreen> {
  /// Días hacia atrás (null = todos).
  int? _dias = 30;
  Future<List<Desafio>>? _lista;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _lista ??= _cargar();
  }

  Future<List<Desafio>> _cargar() async {
    try {
      final r = await AppScope.of(context).client
          .rpc<dynamic>('desafio_historial', params: {'p_dias': _dias});
      return [
        for (final x in (r is List ? r : const []))
          Desafio(Map<String, dynamic>.from(x as Map)),
      ];
    } on Object catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'historial_desafios.cargar');
      return const [];
    }
  }

  void _elegir(int? dias) => setState(() {
    _dias = dias;
    _lista = _cargar();
  });

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final periodos = <(int?, String)>[
      (30, Interfaz.t('liga.historial.dias_30', 'Últimos 30 días')),
      (365, Interfaz.t('liga.historial.anio', 'Este año')),
      (null, Interfaz.t('liga.historial.todos', 'Todos')),
    ];
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              GameTopBar(
                title: Interfaz.t('liga.historial.titulo', 'Mis desafíos'),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Wrap(
                  spacing: 6,
                  children: [
                    for (final (dias, texto) in periodos)
                      ChoiceChip(
                        label: Text(texto),
                        selected: _dias == dias,
                        onSelected: (_) => _elegir(dias),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: FutureBuilder<List<Desafio>>(
                  future: _lista,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final lista = snap.data ?? const <Desafio>[];
                    if (lista.isEmpty) {
                      return Center(
                        child: Text(
                          Interfaz.t(
                            'liga.historial.vacio',
                            'No hay desafíos en este período.',
                          ),
                          style: e.suave,
                        ),
                      );
                    }
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                      children: [
                        for (final d in lista)
                          FilaDesafio(
                            d: d,
                            guardada: false,
                            onJugar: () {},
                            onRechazar: () {},
                            onVer: () => unawaited(
                              Navigator.of(context).push(
                                RutaServidor<void>(
                                  builder: (_) => ResultadoScreen(desafio: d),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
