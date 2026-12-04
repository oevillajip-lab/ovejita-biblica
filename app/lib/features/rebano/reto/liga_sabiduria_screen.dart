import '../../../core/guias/ayuda_al_entrar.dart';
import 'semilla.dart';
import '../rebano_ficha_screen.dart';

import 'package:material_ui/material_ui.dart';

import '../../../core/app_scope.dart';
import '../../../core/errores/errores.dart';
import '../../../core/ui/app_background.dart';
import '../../../core/ui/nav_buttons.dart';
import '../../desafio/insignia.dart';
import 'reto_datos.dart';
import 'titulo_brillante.dart';

/// Liga de Sabiduría: rebaños ordenados por semillas, del mes (vuelve a cero
/// cada mes) o de siempre.
class LigaSabiduriaScreen extends StatefulWidget {
  const LigaSabiduriaScreen({super.key});

  @override
  State<LigaSabiduriaScreen> createState() => _LigaSabiduriaScreenState();
}

class _LigaSabiduriaScreenState extends State<LigaSabiduriaScreen> {
  bool _general = false;
  Future<Map<String, dynamic>?>? _datos;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _datos ??= _cargar();
  }

  Future<Map<String, dynamic>?> _cargar() async {
    try {
      return await RetoRepositorio(AppScope.of(context).client)
          .liga(general: _general);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'liga_sabiduria.cargar');
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    return AyudaAlEntrar(
      clave: 'liga_sabiduria',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                const GameTopBar(title: 'Liga de Sabiduría'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Este mes')),
                      ButtonSegment(value: true, label: Text('General')),
                    ],
                    selected: {_general},
                    onSelectionChanged: (s) => setState(() {
                      _general = s.first;
                      _datos = _cargar();
                    }),
                  ),
                ),
                Expanded(
                  child: FutureBuilder<Map<String, dynamic>?>(
                    future: _datos,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final lista = (snap.data?['lista'] as List?) ?? const [];
                      if (lista.isEmpty) {
                        return Center(
                          child: Text(
                            'Todavía ningún rebaño ganó semillas.',
                            style: e.suave.copyWith(
                              color: TextoFondo.suave(context),
                            ),
                          ),
                        );
                      }
                      return ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          for (final f in lista.cast<Map>())
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => abrirRebano(
                                context,
                                (f['id'] as num).toInt(),
                              ),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: e.tarjeta(
                                  destacar: f['es_mio'] == true,
                                ),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 36,
                                      child: Text(
                                        '${f['puesto']}',
                                        style: e.nombre,
                                      ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${f['nombre']}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: e.nombre,
                                          ),
                                          TituloBrillante(
                                            nombre:
                                                '${(f['titulo'] as Map?)?['nombre'] ?? 'Sembradores'}',
                                            color:
                                                '${(f['titulo'] as Map?)?['color'] ?? 'gris'}',
                                            icono:
                                                (f['titulo'] as Map?)?['icono']
                                                    as String?,
                                            tamano: 13,
                                          ),
                                        ],
                                      ),
                                    ),
                                    SemillaCuenta(
                                      ((f['semillas'] as num?) ?? 0).toInt(),
                                      color: e.texto,
                                    ),
                                  ],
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
      ),
    );
  }
}
