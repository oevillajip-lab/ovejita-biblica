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
import '../../core/interfaz/boton_servidor.dart';
import '../../core/ui/diseno.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/economy_icons.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../desafio/insignia.dart';
import '../intercambios/intercambios_screen.dart';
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

  /// La pestaña de arriba: comprar (false) o intercambiar (true).
  bool _intercambiar = false;

  /// El grupo elegido en Comprar (null: el primero).
  String? _grupo;

  /// Color del botón de arriba que no está elegido.
  static const _apagado = Color(0xFFB9B1A3);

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
      message: [
        if ('${item['texto'] ?? ''}'.isNotEmpty) '${item['texto']}',
        Interfaz.f('wardrobe.tienda_screen.cuesta', 'Cuesta {1} {2}.', [
          item['precio'],
          talentos,
        ]),
      ].join('\n\n'),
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

  /// Cuántos tiene de este objeto.
  int _cuantos(Map<String, dynamic> i) =>
      (i['cuantos'] as num?)?.toInt() ?? (i['tengo'] == true ? 1 : 0);

  /// Los estantes son uno de cada uno; lo demás se puede comprar otra vez
  /// (para intercambiarlo con un amigo).
  bool _unoSolo(Map<String, dynamic> i) =>
      i['lugar'] == 'estante' && _cuantos(i) > 0;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final intercambios =
        AppScope.of(context).config.intercambios['activo'] == true;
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
                // Comprar o intercambiar: dos botones arriba. El elegido con
                // su color; el otro gris, sin transparencia (de noche la luna
                // se veía a través).
                if (intercambios)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            id: 'wardrobe.tienda_screen.pestana_comprar',
                            label: Interfaz.t(
                              'wardrobe.tienda_screen.comprar_pestana',
                              'Comprar',
                            ),
                            color: _intercambiar
                                ? _apagado
                                : PlayfulColors.yellow,
                            compact: true,
                            onPressed: () => _elegir(intercambiar: false),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AppButton(
                            id: 'wardrobe.tienda_screen.pestana_intercambiar',
                            label: Interfaz.t(
                              'wardrobe.tienda_screen.intercambiar_pestana',
                              'Intercambiar',
                            ),
                            color: _intercambiar
                                ? PlayfulColors.purple
                                : _apagado,
                            compact: true,
                            onPressed: () => _elegir(intercambiar: true),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: _intercambiar && intercambios
                      ? const IntercambiosScreen(sinBarra: true)
                      : _comprarVista(e),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Todo lo que se vende, separado como en el Armario (gafas, sombreros,
  /// estantes…), con el texto de cada grupo.
  Widget _comprarVista(EstiloDesafio e) =>
      FutureBuilder<List<Map<String, dynamic>>?>(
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
                  style: e.suave.copyWith(color: TextoFondo.suave(context)),
                ),
              ),
            );
          }
          final grupos = _agrupar(items);
          final elegido =
              grupos.where((g) => g.$1 == _grupo).firstOrNull ?? grupos.first;
          final (_, texto, suyos) = elegido;
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
            children: [
              // Un botón por tipo (túnicas, gorros, gafas…): se ve uno a la
              // vez, sin mezclarse.
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final (nombre, _, _) in grupos)
                    ChoiceChip(
                      label: Text(nombre),
                      selected: nombre == elegido.$1,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: nombre == elegido.$1
                            ? Colors.white
                            : AppColors.textPrimary,
                      ),
                      selectedColor: PlayfulColors.blue,
                      backgroundColor: Colors.white,
                      onSelected: (_) => setState(() => _grupo = nombre),
                    ),
                ],
              ),
              if (texto.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                  child: Text(
                    texto,
                    textAlign: TextAlign.center,
                    style: e.suave.copyWith(color: TextoFondo.suave(context)),
                  ),
                ),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.7,
                children: [for (final i in suyos) _tarjeta(e, i)],
              ),
            ],
          );
        },
      );

  /// Los objetos en los grupos del Armario (lo que el servidor diga en
  /// secciones.json), en ese orden. Lo que no cae en ninguno va al final.
  List<(String, String, List<Map<String, dynamic>>)> _agrupar(
    List<Map<String, dynamic>> items,
  ) {
    final catalogo = AccessoryCatalog.cached;
    final salida = <(String, String, List<Map<String, dynamic>>)>[];
    final usados = <Map<String, dynamic>>{};
    for (final p in catalogo?.pestanas ?? const <PestanaArmario>[]) {
      final suyos = [
        for (final i in items)
          if (p.secciones.contains(i['lugar'])) i,
      ];
      if (suyos.isEmpty) continue;
      usados.addAll(suyos);
      salida.add((p.name, p.texto, suyos));
    }
    final resto = items.where((i) => !usados.contains(i)).toList();
    if (resto.isNotEmpty) {
      final otros = Interfaz.t('wardrobe.tienda_screen.otros', 'Otros');
      salida.add((otros, '', resto));
    }
    return salida;
  }

  void _elegir({required bool intercambiar}) =>
      setState(() => _intercambiar = intercambiar);

  /// Lo que dice el botón de cada objeto.
  String _etiqueta(Map<String, dynamic> i) {
    if (_unoSolo(i)) {
      return Interfaz.t('wardrobe.tienda_screen.ya_es_tuyo', '¡Ya es tuyo!');
    }
    if (_cerrado(i)) {
      final nivel = i['nivel'];
      return Interfaz.f('wardrobe.tienda_screen.nivel', 'Nivel {1}', [nivel]);
    }
    final precio = i['precio'];
    return Interfaz.f('wardrobe.tienda_screen.talentos', '{1} talentos', [
      precio,
    ]);
  }

  /// Un objeto, chiquito (cuatro por fila): el dibujo, el nombre y el precio.
  /// Se toca entero: sale su ficha con la historia y el botón de comprar.
  Widget _tarjeta(EstiloDesafio e, Map<String, dynamic> i) {
    final cuantos = _cuantos(i);
    final sinPrecio = _unoSolo(i) || _cerrado(i);
    final tocar = _unoSolo(i) || _comprando != null
        ? null
        : _cerrado(i)
        ? () => _verCerrado(i)
        : () => _comprar(i);
    return BotonServidor(
      id: 'wardrobe.tienda_screen.objeto',
      child: GestureDetector(
        onTap: tocar,
        child: Container(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: PlayfulColors.outline, width: 2),
          ),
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
                    if (_comprando == '${i['id']}')
                      const Center(child: CircularProgressIndicator()),
                    // Lo que ya tiene: cuántos (se puede comprar otro para
                    // intercambiar).
                    if (cuantos > 0)
                      Align(
                        alignment: Alignment.topLeft,
                        child: _Globito(texto: '×$cuantos'),
                      ),
                  ],
                ),
              ),
              Text(
                '${i['nombre']}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 2),
                decoration: BoxDecoration(
                  color: PlayfulColors.yellow,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (!sinPrecio) ...[
                      const TalentoIcon(size: 13),
                      const SizedBox(width: 3),
                    ],
                    Flexible(
                      child: TextoUnaLinea(
                        sinPrecio ? _etiqueta(i) : '${i['precio']}',
                        estilo: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cartelito naranja (por ejemplo «×2») sobre un objeto.
class _Globito extends StatelessWidget {
  const _Globito({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
    decoration: BoxDecoration(
      color: PlayfulColors.orange,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      texto,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}
