import '../../core/guias/ayuda_al_entrar.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/app_state.dart';
import '../../core/errores/errores.dart';
import '../../core/servidor/mensajes_servidor.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../desafio/insignia.dart';

/// Tienda: accesorios que se compran con talentos (precios en el servidor,
/// tabla tienda).
class TiendaScreen extends StatefulWidget {
  const TiendaScreen({super.key});

  @override
  State<TiendaScreen> createState() => _TiendaScreenState();
}

class _TiendaScreenState extends State<TiendaScreen> {
  Future<List<Map<String, dynamic>>?>? _items;
  String? _comprando;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _items ??= _cargar();
  }

  Future<List<Map<String, dynamic>>?> _cargar() async {
    try {
      final r = await AppScope.of(context).client.rpc<dynamic>('tienda_lista');
      return [
        for (final i in (r as List? ?? const []))
          Map<String, dynamic>.from(i as Map),
      ];
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'tienda.cargar');
      return null;
    }
  }

  Future<void> _comprar(Map<String, dynamic> item) async {
    final app = AppScope.of(context);
    final talentos = app.config.economy.coins;
    final si = await showGameDialog(
      context,
      title: '¿Comprar ${item['nombre']}?',
      message: 'Cuesta ${item['precio']} $talentos.',
      picture: SizedBox(
        width: 90,
        height: 90,
        child: GameImage('${item['imagen']}'),
      ),
      confirmLabel: 'Comprar',
      cancelLabel: 'Ahora no',
    );
    if (!si || !mounted) return;
    setState(() => _comprando = '${item['id']}');
    Map<String, dynamic> r;
    try {
      final x = await app.client.rpc<dynamic>(
        'tienda_comprar',
        params: {'p_id': item['id']},
      );
      r = x is Map ? Map<String, dynamic>.from(x) : const {};
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'tienda.comprar');
      if (mounted) {
        setState(() => _comprando = null);
        await mostrarAvisoConexion(context);
      }
      return;
    }
    if (!mounted) return;
    setState(() => _comprando = null);
    if (r['ok'] == true) {
      app.applyTotals(r);
      await app.claimAccessories();
      if (!mounted) return;
      showGameToast(context, '¡${item['nombre']} ya está en tu armario!');
      setState(() => _items = _cargar());
      return;
    }
    await showGameDialog(
      context,
      title: 'No se pudo comprar',
      message: MensajesServidor.de(
        r['reason'] as String?,
        'Intenta de nuevo en un rato.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    return AyudaAlEntrar(
      clave: 'tienda',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                const GameTopBar(title: 'Tienda', showHome: false),
                Expanded(
                  child: FutureBuilder<List<Map<String, dynamic>>?>(
                    future: _items,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final items = snap.data;
                      if (items == null || items.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              items == null
                                  ? 'La tienda necesita conexión.'
                                  : 'Pronto habrá accesorios a la venta.',
                              textAlign: TextAlign.center,
                              style: e.suave.copyWith(
                                color: TextoFondo.suave(context),
                              ),
                            ),
                          ),
                        );
                      }
                      return GridView.count(
                        crossAxisCount: 2,
                        padding: const EdgeInsets.all(16),
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.78,
                        children: [
                          for (final i in items)
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: e.tarjeta(),
                              child: Column(
                                children: [
                                  Expanded(child: GameImage('${i['imagen']}')),
                                  Text(
                                    '${i['nombre']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: e.nombre,
                                  ),
                                  const SizedBox(height: 6),
                                  AppButton(
                                    label: i['tengo'] == true
                                        ? '¡Ya es tuyo!'
                                        : '${i['precio']} talentos',
                                    color: PlayfulColors.yellow,
                                    compact: true,
                                    busy: _comprando == '${i['id']}',
                                    onPressed:
                                        i['tengo'] == true || _comprando != null
                                        ? null
                                        : () => _comprar(i),
                                  ),
                                ],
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
