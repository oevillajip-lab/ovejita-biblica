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
import '../mascot/estante_ventana.dart';
import '../mascot/ovejita_escena.dart';
import 'ficha_accesorio.dart';
import 'tienda_screen.dart';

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
    Accessory? estante;
    for (final id in _worn!.values) {
      final x = catalog.byId(id);
      if (x != null && catalog.seccionDe(x).modo == ModoSeccion.estante) {
        estante = x;
      }
    }
    final lugares = estante?.lugares;
    if (lugares == null) {
      showGameToast(
        context,
        'Primero elige un estante para mostrar tus tesoros.',
      );
      return;
    }
    final ocupados = tesorosPuestos(_worn!).keys.toSet();
    for (var i = 0; i < lugares.total; i++) {
      if (!ocupados.contains(i)) {
        setState(() => _worn![claveTesoro(i)] = a.id);
        return;
      }
    }
    showGameToast(
      context,
      'Tu estante está lleno. Saca un tesoro o consigue un estante más grande.',
    );
  }

  bool _puesto(Accessory a, AccessoryCatalog catalog) =>
      catalog.seccionDe(a).modo == ModoSeccion.tesoro
      ? _worn!.entries.any(
          (e) => e.key.startsWith('tesoro:') && e.value == a.id,
        )
      : _worn![a.slot] == a.id;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await AppScope.of(context)
          .updateMascotLook(characterId: _character, accessories: _worn);
      if (mounted) Navigator.of(context).pop();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'wardrobe_screen.save');
      if (mounted) {
        showGameToast(context, 'No se pudo guardar. Revisa tu conexión.');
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
                    const GameTopBar(title: 'Armario', showHome: false),
                    // Tienda: accesorios que se compran con talentos.
                    Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: TextButton.icon(
                          onPressed: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const TiendaScreen(),
                              ),
                            );
                            if (mounted) setState(() {});
                          },
                          icon: const Icon(Icons.storefront_outlined),
                          label: const Text('Tienda'),
                        ),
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
                        for (final (id, label) in const [
                          ('ovejita', 'Ovejita'),
                          ('ovejito', 'Carnerito'),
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
                                            onLongPress: () =>
                                                mostrarFichaAccesorio(
                                                  context,
                                                  a,
                                                  tengo:
                                                      (AppScope.of(
                                                            context,
                                                          ).ownedAccessories[a
                                                              .id] ??
                                                          0) >
                                                      0,
                                                ),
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
                                      label: 'Guardar',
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

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.item,
    required this.selected,
    required this.count,
    required this.onTap,
    required this.onLongPress,
  });

  final VoidCallback onLongPress;
  final Accessory item;
  final bool selected;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: item.name,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFF3C4) : const Color(0xFFF7F4EE),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? PlayfulColors.orange : const Color(0xFFE3DED3),
              width: selected ? 3 : 1.5,
            ),
          ),
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Bloqueado: se ve apagado con su candado, para saber
                    // que existe (al tocarlo dice cómo se consigue).
                    Opacity(
                      opacity: count > 0 ? 1 : 0.35,
                      child: GameImage(item.icono),
                    ),
                    if (count <= 0)
                      Align(
                        alignment: Alignment.topLeft,
                        child: Icon(
                          Icons.lock_rounded,
                          color: AppColors.textPrimary,
                          size: 20,
                        ),
                      ),
                    if (count > 1)
                      Align(
                        alignment: Alignment.topRight,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: PlayfulColors.orange,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'x$count',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
