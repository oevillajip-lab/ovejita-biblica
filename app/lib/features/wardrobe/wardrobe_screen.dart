import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_dialog.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../adventure/adventure_map.dart';
import '../../core/errores/errores.dart';
import '../../core/app_state.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/accessories/estantes.dart';
import '../mascot/ovejita_escena.dart';
import '../intercambios/ofrecer.dart';
import 'carrusel_secciones.dart';
import 'ficha_accesorio.dart';
import '../../core/novedades/marca_nuevo.dart';
import '../../core/novedades/novedades.dart';
import 'tienda_screen.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';

part 'widgets/piezas.dart';

/// Armario: elegir ovejita u ovejito y probarse accesorios (uno por lugar).
/// Los cambios se ven al instante y se guardan con "Guardar".
class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({super.key, this.mostrar});

  /// El accesorio al que lleva un aviso: se abre en su sección, se baja
  /// hasta él y se ve marcado «¡Nuevo!» hasta que se mira.
  final String? mostrar;

  @override
  State<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends State<WardrobeScreen> {
  late final Future<AccessoryCatalog> _catalog = AccessoryCatalog.load();

  /// Para bajar hasta [WardrobeScreen.mostrar] una sola vez.
  final _llaveFoco = GlobalKey();
  bool _bajo = false;

  @override
  void initState() {
    super.initState();
    unawaited(Novedades.instancia.cargar());
    Novedades.instancia.addListener(_novedadesCambio);
    // El mapa (para decir en qué zona se gana cada cosa) y el catálogo al día.
    unawaited(AdventureMap.load());
    unawaited(AccessoryCatalog.actualizar());
    _cambios = AccessoryCatalog.cambios.stream.listen((_) {
      if (mounted) setState(() {});
    });
  }

  StreamSubscription<void>? _cambios;

  void _novedadesCambio() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    Novedades.instancia.removeListener(_novedadesCambio);
    _cambios?.cancel();
    super.dispose();
  }

  String? _character;
  Map<String, String>? _worn;

  /// Pestaña elegida (null = la primera que traiga el catálogo).
  String? _pestana;
  bool _saving = false;

  void _init() {
    final m = AppScope.of(context).mascot;
    _character ??= m?.characterId ?? 'ovejita';
    _worn ??= Map.of(m?.equippedAccessories ?? const {});
  }

  bool get _changed {
    final m = AppScope.of(context).mascot;
    if (m == null) return false;
    if (_character != m.characterId) return true;
    final a = m.equippedAccessories;
    final b = _worn!;
    return a.length != b.length || a.entries.any((e) => b[e.key] != e.value);
  }

  void _toggle(Accessory a, AccessoryCatalog catalog) {
    final owned = AppScope.of(context).ownedAccessories[a.id] ?? 0;
    if (owned <= 0) {
      mostrarFichaAccesorio(context, a, tengo: false);
      return;
    }
    if (catalog.seccionDe(a).modo == ModoSeccion.tesoro) {
      _ponerTesoro(a, catalog);
      return;
    }
    // Los estantes no se "ponen": todos los que tienes son hojas de tu
    // estante de tesoros.
    if (catalog.seccionDe(a).modo == ModoSeccion.estante) {
      mostrarFichaAccesorio(context, a, tengo: true);
      return;
    }
    setState(() {
      if (_worn![a.slot] == a.id) {
        _worn!.remove(a.slot);
      } else {
        _worn![a.slot] = a.id;
      }
    });
  }

  /// Un tesoro va al primer lugar libre del estante (o sale si ya estaba).
  void _ponerTesoro(Accessory a, AccessoryCatalog catalog) {
    final puesto = _worn!.entries
        .where((e) => e.key.startsWith('tesoro:') && e.value == a.id)
        .map((e) => e.key)
        .firstOrNull;
    if (puesto != null) {
      setState(() => _worn!.remove(puesto));
      return;
    }
    final propios = _propios(catalog);
    if (propios.isEmpty) {
      showGameToast(
        context,
        Interfaz.t(
          'wardrobe.wardrobe_screen.para_mostrar_tus_tesoros_a_t',
          'Para mostrar tus tesoros a tus amigos, consigue un estante en la tienda.',
        ),
      );
      return;
    }
    final lugar = Estantes.libre(propios, _worn!);
    if (lugar == null) {
      showGameToast(
        context,
        Interfaz.t(
          'wardrobe.wardrobe_screen.tus_estantes_estan_llenos_sa',
          'Tus estantes están llenos. Saca un tesoro o consigue otro estante.',
        ),
      );
      return;
    }
    setState(() {
      _worn = Estantes.normalizar(_worn!, propios)
        ..[Estantes.clave(lugar.estante, lugar.lugar)] = a.id;
    });
  }

  /// Ficha del objeto; si es repetido (y los intercambios están
  /// encendidos), con el botón para ofrecérselo a un amigo.
  Future<void> _ficha(Accessory a) async {
    final tengo = (AppScope.of(context).ownedAccessories[a.id] ?? 0) > 0;
    final intercambiar = puedeIntercambiar(context, a);
    final si = await mostrarFichaAccesorio(
      context,
      a,
      tengo: tengo,
      accion: intercambiar
          ? Interfaz.t('wardrobe.wardrobe_screen.intercambiar', 'Intercambiar')
          : null,
    );
    if (si && intercambiar && mounted) await ofrecerIntercambio(context, a);
  }

  void _elegirPestana(AccessoryCatalog catalog, String nombre) {
    final p = catalog.pestanas.where((p) => p.name == nombre).firstOrNull;
    if (p != null) setState(() => _pestana = p.id);
  }

  Future<void> _abrirTienda(BuildContext context) async {
    await Navigator.of(context)
        .push(RutaServidor<void>(builder: (_) => const TiendaScreen()));
    if (mounted) setState(() {});
  }

  /// La pestaña abierta: la elegida, o la primera si todavía no eligió (o si
  /// la que tenía desapareció al cambiar las secciones en el servidor).
  PestanaArmario _actual(AccessoryCatalog catalog) {
    final pestanas = catalog.pestanas;
    for (final p in pestanas) {
      if (p.id == _pestana) return p;
    }
    // Llegó desde un aviso: abre en la sección del accesorio.
    final a = widget.mostrar == null ? null : catalog.byId(widget.mostrar!);
    if (a != null) {
      for (final p in pestanas) {
        if (p.secciones.contains(a.slot)) return p;
      }
    }
    return pestanas.first;
  }

  /// En Tesoros, Medallas y Estantes, si todavía no tiene estante, se le
  /// sugiere: sin estante no tiene dónde ponerlos.
  bool _sugerirEstante(AccessoryCatalog catalog) {
    final modos = _actual(catalog).secciones
        .map((s) => catalog.seccion(s)?.modo);
    return modos.any(
          (m) => m == ModoSeccion.tesoro || m == ModoSeccion.estante,
        ) &&
        _propios(catalog).isEmpty;
  }

  List<Accessory> _propios(AccessoryCatalog catalog) =>
      Estantes.propios(catalog, AppScope.of(context).ownedAccessories);

  bool _puesto(Accessory a, AccessoryCatalog catalog) =>
      switch (catalog.seccionDe(a).modo) {
        ModoSeccion.tesoro => _worn!.entries.any(
          (e) => e.key.startsWith('tesoro:') && e.value == a.id,
        ),
        // Todos los estantes que tienes se usan (una hoja cada uno).
        ModoSeccion.estante =>
          (AppScope.of(context).ownedAccessories[a.id] ?? 0) > 0,
        _ => _worn![a.slot] == a.id,
      };

  Future<void> _save() async {
    setState(() => _saving = true);
    final catalog = AccessoryCatalog.cached;
    try {
      await AppScope.of(context).updateMascotLook(
        characterId: _character,
        accessories: catalog == null
            ? _worn
            : Estantes.normalizar(_worn!, _propios(catalog)),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'wardrobe_screen.save');
      if (mounted) {
        showGameToast(
          context,
          Interfaz.t(
            'wardrobe.wardrobe_screen.no_se_pudo_guardar_revisa_tu',
            'No se pudo guardar. Revisa tu conexión.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    _init();
    final playful = AppStyleData.of(context).isPlayful;
    return AyudaAlEntrar(
      clave: 'armario',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: FutureBuilder<AccessoryCatalog>(
              future: _catalog,
              builder: (context, snap) {
                final catalog = AccessoryCatalog.cached ?? snap.data;
                return Column(
                  children: [
                    GameTopBar(
                      title: Interfaz.t(
                        'wardrobe.wardrobe_screen.armario',
                        'Armario',
                      ),
                      showHome: false,
                    ),
                    // Todo se desliza junto: la ovejita, los botones y la
                    // grilla. Guardar queda fijo abajo, encima de la grilla.
                    Expanded(
                      child: Stack(
                        children: [
                          CustomScrollView(
                            slivers: [
                              SliverToBoxAdapter(
                                child: _cabecera(context, playful),
                              ),
                              // El panel blanco llena hasta abajo aunque
                              // haya pocos objetos: sin huecos vacíos.
                              SliverFillRemaining(
                                hasScrollBody: false,
                                child: _panel(catalog, playful),
                              ),
                            ],
                          ),
                          Positioned(
                            left: 16,
                            right: 16,
                            bottom: 12,
                            child: AppButton(
                              id: 'wardrobe.wardrobe_screen.guardar',
                              label: Interfaz.t(
                                'wardrobe.wardrobe_screen.guardar_2',
                                'Guardar',
                              ),
                              color: PlayfulColors.green,
                              busy: _saving,
                              onPressed: _changed ? _save : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// El botón de la Tienda (del juego, siempre legible: no queda detrás del
  /// sol ni se pierde de noche), la ovejita y ovejita/carnerito. Comprar e
  /// intercambiar están en la Tienda.
  Widget _cabecera(BuildContext context, bool playful) {
    return Column(
      children: [
        // La ovejita más chica, y la Tienda al costado: deja más lugar abajo
        // para ver lo que hay en el armario.
        Stack(
          children: [
            LayoutBuilder(
              builder: (context, box) => Center(
                child: OvejitaEscena(
                  characterId: _character!,
                  mood: MascotMood.happy,
                  accessories: _worn!,
                  size: box.maxWidth * 0.32,
                ),
              ),
            ),
            Positioned(
              right: 14,
              top: 4,
              child: _BotonTienda(onTocar: () => _abrirTienda(context)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Ovejita u ovejito.
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (id, label) in [
              (
                'ovejita',
                Interfaz.t('wardrobe.wardrobe_screen.ovejita', 'Ovejita'),
              ),
              (
                'ovejito',
                Interfaz.t('wardrobe.wardrobe_screen.carnerito', 'Carnerito'),
              ),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: ChoiceChip(
                  label: Text(label),
                  selected: _character == id,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _character == id
                        ? Colors.white
                        : AppColors.textPrimary,
                  ),
                  selectedColor: playful
                      ? PlayfulColors.purple
                      : AppColors.gold,
                  backgroundColor: Colors.white,
                  onSelected: (_) => setState(() => _character = id),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  /// El panel blanco: los botones de cada sección (todos a la vista, en
  /// las filas que hagan falta), el texto de la abierta y sus objetos.
  ///
  /// Sin grillas ni LayoutBuilder adentro: el panel llena el alto que sobra
  /// y para eso Flutter le pregunta cuánto mide antes de dibujarlo.
  Widget _panel(AccessoryCatalog? catalog, bool playful) {
    final actual = catalog == null ? null : _actual(catalog);
    // Tres por fila, del mismo ancho, con el ancho de la pantalla.
    const margen = 12.0;
    const separacion = 10.0;
    // El borde del panel también ocupa lugar: sin restarlo, el tercero
    // no entra y baja solo a la fila siguiente.
    final borde = playful ? 3.0 : 1.0;
    final pantalla = MediaQuery.sizeOf(context).width;
    final libre = pantalla - borde * 2 - margen * 2 - separacion * 2;
    final ancho = (libre / 3).floorToDouble();
    final tengo = AppScope.of(context).ownedAccessories;
    // En el Armario solo lo que ya tiene: lo demás se compra en la Tienda o
    // se gana jugando.
    final suyos = actual == null
        ? const <Accessory>[]
        : [
            for (final a in catalog!.items)
              if (actual.secciones.contains(a.slot) && (tengo[a.id] ?? 0) > 0)
                a,
          ];
    if (!_bajo &&
        widget.mostrar != null &&
        suyos.any((a) => a.id == widget.mostrar)) {
      _bajo = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _llaveFoco.currentContext;
        if (!mounted || ctx == null || !ctx.mounted) return;
        unawaited(
          Scrollable.ensureVisible(
            ctx,
            alignment: 0.3,
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeInOutCubic,
          ),
        );
      });
    }
    return Container(
      // Sin esto los hijos se dibujan encima del borde y fuera de la curva.
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: borde,
        ),
      ),
      child: catalog == null || actual == null
          ? const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 14, 0, 4),
                  child: CarruselSecciones(
                    nombres: [for (final p in catalog.pestanas) p.name],
                    elegido: actual.name,
                    onElegir: (n) => _elegirPestana(catalog, n),
                  ),
                ),
                if (actual.texto.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: Text(
                      actual.texto,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                if (_sugerirEstante(catalog))
                  _SugerirEstante(onTienda: () => _abrirTienda(context)),
                if (suyos.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
                    child: Text(
                      Interfaz.t(
                        'wardrobe.wardrobe_screen.todavia_no_tienes',
                        'Todavía no tienes nada aquí. Mira la Tienda o juega para ganar premios.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                Padding(
                  // Abajo deja lugar para Guardar, que va encima.
                  padding: const EdgeInsets.fromLTRB(margen, 6, margen, 96),
                  child: Wrap(
                    spacing: separacion,
                    runSpacing: separacion,
                    children: [
                      for (final a in suyos)
                        SizedBox(
                          key: a.id == widget.mostrar ? _llaveFoco : null,
                          width: ancho,
                          height: ancho,
                          child: _ItemTile(
                            item: a,
                            selected: _puesto(a, catalog),
                            count: tengo[a.id] ?? 0,
                            nuevo: Novedades.instancia.esNuevo(
                              'accesorio',
                              a.id,
                            ),
                            onTap: () {
                              Novedades.instancia.visto('accesorio', a.id);
                              _toggle(a, catalog);
                            },
                            onLongPress: () {
                              Novedades.instancia.visto('accesorio', a.id);
                              unawaited(_ficha(a));
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
