import '../../core/guias/ayuda_al_entrar.dart';

import 'package:material_ui/material_ui.dart';

import 'package:flutter/foundation.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/accessories/estantes.dart';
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
import '../../core/interfaz/interfaz.dart';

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

  /// Se abre desde cierto nivel y todavía no llegó.
  bool _cerrado(Map<String, dynamic> i) =>
      i['tengo'] != true && i['abierto'] == false;

  Future<void> _verCerrado(Map<String, dynamic> i) => showGameDialog(
    context,
    title: '${i['nombre']}',
    message: Interfaz.f(
      'wardrobe.tienda_screen.se_abre_en_el_nivel_cuesta',
      'Se abre en el nivel {1} ({2}). Cuesta {3} talentos. ¡Sigue sumando Pasos!',
      [
        i['nivel'],
        AppScope.of(context).config.economy
            .levelName((i['nivel'] as num?)?.toInt() ?? 1),
        i['precio'],
      ],
    ),
    picture: SizedBox(
      width: 90,
      height: 90,
      child: Opacity(opacity: 0.6, child: GameImage('${i['imagen']}')),
    ),
  );

  Future<void> _comprar(Map<String, dynamic> item) async {
    final app = AppScope.of(context);
    final talentos = app.config.economy.coins;
    final si = await showGameDialog(
      context,
      title: Interfaz.f('wardrobe.tienda_screen.comprar_2', '¿Comprar {1}?', [
        item['nombre'],
      ]),
      message: Interfaz.f('wardrobe.tienda_screen.cuesta', 'Cuesta {1} {2}.', [
        item['precio'],
        talentos,
      ]),
      picture: SizedBox(
        width: 90,
        height: 90,
        child: GameImage('${item['imagen']}'),
      ),
      confirmLabel: Interfaz.t('wardrobe.tienda_screen.comprar', 'Comprar'),
      cancelLabel: Interfaz.t('wardrobe.tienda_screen.ahora_no', 'Ahora no'),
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
      if (item['lugar'] == 'estante') await _estrenarEstante(app);
      if (!mounted) return;
      showGameToast(
        context,
        item['lugar'] == 'estante'
            ? Interfaz.f(
                'wardrobe.tienda_screen.ya_esta_junto_a_tu_ovejita',
                '¡{1} ya está junto a tu ovejita!',
                [item['nombre']],
              )
            : Interfaz.f(
                'wardrobe.tienda_screen.ya_esta_en_tu_armario',
                '¡{1} ya está en tu armario!',
                [item['nombre']],
              ),
      );
      setState(() => _items = _cargar());
      return;
    }
    await showGameDialog(
      context,
      title: Interfaz.t(
        'wardrobe.tienda_screen.no_se_pudo_comprar',
        'No se pudo comprar',
      ),
      message: MensajesServidor.de(
        r['reason'] as String?,
        Interfaz.t(
          'wardrobe.tienda_screen.intenta_de_nuevo_en_un_rato',
          'Intenta de nuevo en un rato.',
        ),
      ),
    );
  }

  /// Un estante nuevo se suma como hoja; si es el más caro, pasa a ser el
  /// ícono que ven los demás.
  Future<void> _estrenarEstante(AppState app) async {
    final catalog = AccessoryCatalog.cached ?? await AccessoryCatalog.load();
    final puestos = app.mascot?.equippedAccessories ?? const {};
    final nuevos = Estantes.normalizar(
      puestos,
      Estantes.propios(catalog, app.ownedAccessories),
    );
    if (mapEquals(nuevos, puestos)) return;
    try {
      await app.updateMascotLook(accessories: nuevos);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'tienda.estrenar_estante');
    }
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
                GameTopBar(
                  title: Interfaz.t('wardrobe.tienda_screen.tienda', 'Tienda'),
                  showHome: false,
                ),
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
                                  ? Interfaz.t(
                                      'wardrobe.tienda_screen.la_tienda_necesita_conexion',
                                      'La tienda necesita conexión.',
                                    )
                                  : Interfaz.t(
                                      'wardrobe.tienda_screen.pronto_habra_accesorios_a_la_venta',
                                      'Pronto habrá accesorios a la venta.',
                                    ),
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
                                  Expanded(
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        Opacity(
                                          opacity: _cerrado(i) ? 0.45 : 1,
                                          child: GameImage('${i['imagen']}'),
                                        ),
                                        if (_cerrado(i))
                                          const Align(
                                            alignment: Alignment.topRight,
                                            child: Icon(
                                              Icons.lock_rounded,
                                              size: 20,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${i['nombre']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: e.nombre,
                                  ),
                                  const SizedBox(height: 6),
                                  AppButton(
                                    id: 'wardrobe.tienda_screen.boton',
                                    label: i['tengo'] == true
                                        ? Interfaz.t(
                                            'wardrobe.tienda_screen.ya_es_tuyo',
                                            '¡Ya es tuyo!',
                                          )
                                        : _cerrado(i)
                                        ? Interfaz.f(
                                            'wardrobe.tienda_screen.nivel',
                                            'Nivel {1}',
                                            [i['nivel']],
                                          )
                                        : Interfaz.f(
                                            'wardrobe.tienda_screen.talentos',
                                            '{1} talentos',
                                            [i['precio']],
                                          ),
                                    color: PlayfulColors.yellow,
                                    compact: true,
                                    busy: _comprando == '${i['id']}',
                                    onPressed:
                                        i['tengo'] == true || _comprando != null
                                        ? null
                                        : _cerrado(i)
                                        ? () => _verCerrado(i)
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
