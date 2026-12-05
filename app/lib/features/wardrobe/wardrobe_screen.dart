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
import '../intercambios/intercambios_screen.dart';
import '../intercambios/ofrecer.dart';
import 'ficha_accesorio.dart';
import 'tienda_screen.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';

part 'widgets/piezas.dart';

/// Armario: elegir ovejita u ovejito y probarse accesorios (uno por lugar).
/// Los cambios se ven al instante y se guardan con "Guardar".
class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({super.key});

  @override
  State<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends State<WardrobeScreen> {
  late final Future<AccessoryCatalog> _catalog = AccessoryCatalog.load();
  @override
  void initState() {
    super.initState();
    // El mapa (para decir en qué zona se gana cada cosa) y el catálogo al día.
    unawaited(AdventureMap.load());
    unawaited(AccessoryCatalog.actualizar());
    _cambios = AccessoryCatalog.cambios.stream.listen((_) {
      if (mounted) setState(() {});
    });
  }

  StreamSubscription<void>? _cambios;

  @override
  void dispose() {
    _cambios?.cancel();
    super.dispose();
  }

  String? _character;
  Map<String, String>? _worn;
  String _slot = 'cabeza';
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

  Future<void> _abrirTienda(BuildContext context) async {
    await Navigator.of(context)
        .push(RutaServidor<void>(builder: (_) => const TiendaScreen()));
    if (mounted) setState(() {});
  }

  /// En Cajones y Estantes, si todavía no tiene estante, se le sugiere.
  bool _sugerirEstante(AccessoryCatalog catalog) {
    final modo = catalog.seccion(_slot)?.modo;
    return (modo == ModoSeccion.tesoro || modo == ModoSeccion.estante) &&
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
                    // Tienda: accesorios que se compran con talentos.
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (AppScope.of(context)
                                  .config
                                  .intercambios['activo'] ==
                              true)
                            BotonServidor(
                              id: 'wardrobe.wardrobe_screen.intercambios',
                              child: TextButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  RutaServidor<void>(
                                    builder: (_) => const IntercambiosScreen(),
                                  ),
                                ),
                                icon: const Icon(Icons.swap_horiz_rounded),
                                label: Text(
                                  Interfaz.t(
                                    'wardrobe.wardrobe_screen.intercambios_2',
                                    'Intercambios',
                                  ),
                                ),
                              ),
                            ),
                          BotonServidor(
                            id: 'wardrobe.wardrobe_screen.tienda',
                            child: TextButton.icon(
                              onPressed: () => _abrirTienda(context),
                              icon: const Icon(Icons.storefront_outlined),
                              label: Text(
                                Interfaz.t(
                                  'wardrobe.wardrobe_screen.tienda_2',
                                  'Tienda',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    LayoutBuilder(
                      builder: (context, box) => OvejitaEscena(
                        characterId: _character!,
                        mood: MascotMood.happy,
                        accessories: _worn!,
                        size: box.maxWidth * 0.42,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Ovejita u ovejito.
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final (id, label) in [
                          (
                            'ovejita',
                            Interfaz.t(
                              'wardrobe.wardrobe_screen.ovejita',
                              'Ovejita',
                            ),
                          ),
                          (
                            'ovejito',
                            Interfaz.t(
                              'wardrobe.wardrobe_screen.carnerito',
                              'Carnerito',
                            ),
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
                              onSelected: (_) =>
                                  setState(() => _character = id),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(28),
                          ),
                          border: Border.all(
                            color: playful
                                ? PlayfulColors.outline
                                : AppColors.goldSoft,
                            width: playful ? 3 : 1,
                          ),
                        ),
                        child: catalog == null
                            ? const Center(child: CircularProgressIndicator())
                            : Column(
                                children: [
                                  SizedBox(
                                    height: 54,
                                    child: ListView(
                                      scrollDirection: Axis.horizontal,
                                      padding: const EdgeInsets.fromLTRB(
                                        12,
                                        10,
                                        12,
                                        4,
                                      ),
                                      children: [
                                        for (final s in catalog.slots.where(
                                          (s) => s.visible,
                                        ))
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              right: 8,
                                            ),
                                            child: ChoiceChip(
                                              label: Text(s.name),
                                              selected: _slot == s.id,
                                              labelStyle: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                color: _slot == s.id
                                                    ? Colors.white
                                                    : AppColors.textPrimary,
                                              ),
                                              selectedColor: playful
                                                  ? PlayfulColors.blue
                                                  : AppColors.gold,
                                              onSelected: (_) =>
                                                  setState(() => _slot = s.id),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (catalog.seccion(_slot)?.texto
                                      case final t? when t.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        2,
                                        16,
                                        4,
                                      ),
                                      child: Text(
                                        t,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  if (_sugerirEstante(catalog))
                                    _SugerirEstante(
                                      onTienda: () => _abrirTienda(context),
                                    ),
                                  Expanded(
                                    child: GridView.count(
                                      crossAxisCount: 3,
                                      padding: const EdgeInsets.fromLTRB(
                                        12,
                                        6,
                                        12,
                                        12,
                                      ),
                                      mainAxisSpacing: 10,
                                      crossAxisSpacing: 10,
                                      children: [
                                        for (final a in catalog.items.where(
                                          (a) => a.slot == _slot,
                                        ))
                                          _ItemTile(
                                            item: a,
                                            selected: _puesto(a, catalog),
                                            count:
                                                AppScope.of(context)
                                                    .ownedAccessories[a.id] ??
                                                0,
                                            onTap: () => _toggle(a, catalog),
                                            onLongPress: () => _ficha(a),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      0,
                                      16,
                                      12,
                                    ),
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
}
