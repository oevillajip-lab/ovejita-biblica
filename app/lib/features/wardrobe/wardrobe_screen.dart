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
import '../mascot/mascot_avatar.dart';
import '../../core/errores/errores.dart';
import '../../core/app_state.dart';
import '../../core/guias/ayuda_al_entrar.dart';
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
  List<String> _zoneNames = const [];

  @override
  void initState() {
    super.initState();
    AdventureMap.load().then((m) {
      if (mounted) {
        setState(() => _zoneNames = [for (final z in m.zones) z.name]);
      }
    });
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

  void _toggle(Accessory a, List<String> zoneNames) {
    final owned = AppScope.of(context).ownedAccessories[a.id] ?? 0;
    if (owned <= 0) {
      final where = a.zone >= 1 && a.zone <= zoneNames.length
          ? zoneNames[a.zone - 1]
          : 'la aventura';
      showGameToast(
        context,
        'Lo ganás al completar la zona "$where".',
        icon: const Icon(Icons.lock_rounded, color: AppColors.textPrimary),
      );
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
                final catalog = snap.data;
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
                      builder: (context, box) => MascotAvatar(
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
                                        for (final s in catalog.slots)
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
                                            selected: _worn![a.slot] == a.id,
                                            count:
                                                AppScope.of(context)
                                                    .ownedAccessories[a.id] ??
                                                0,
                                            onTap: () => _toggle(a, _zoneNames),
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
  });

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
                    // Bloqueado: solo el candado. La imagen se descarga
                    // cuando se gana.
                    if (count > 0) GameImage(item.image),
                    if (count <= 0)
                      const Center(
                        child: Icon(
                          Icons.lock_rounded,
                          color: AppColors.textPrimary,
                          size: 26,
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
                style: const TextStyle(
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
