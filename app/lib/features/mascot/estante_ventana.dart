import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/app_scope.dart';
import '../../core/app_state.dart';
import '../../core/errores/errores.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/navegacion/ir_a.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/diseno.dart';
import '../../core/ui/game_image.dart';
import '../wardrobe/ficha_accesorio.dart';

/// Clave de un lugar del estante en los accesorios puestos.
String claveTesoro(int i) => 'tesoro:$i';

/// Tesoros puestos en el estante: lugar -> id.
Map<int, String> tesorosPuestos(Map<String, String> puestos) {
  final out = <int, String>{};
  for (final e in puestos.entries) {
    if (!e.key.startsWith('tesoro:')) continue;
    final i = int.tryParse(e.key.substring(7));
    if (i != null) out[i] = e.value;
  }
  return out;
}

/// Abre el estante: no se dibuja el mueble, se ve lo que hay dentro en
/// tarjetitas y se puede tocar cada tesoro para saber qué es. Si es el propio ([editable]), se
/// eligen los tesoros de los cajones para cada lugar.
Future<void> abrirEstante(
  BuildContext context, {
  required Accessory estante,
  required Map<String, String> puestos,
  bool editable = false,
}) => showDialog<void>(
  context: context,
  builder: (_) =>
      _EstanteVentana(estante: estante, puestos: puestos, editable: editable),
);

class _EstanteVentana extends StatefulWidget {
  const _EstanteVentana({
    required this.estante,
    required this.puestos,
    required this.editable,
  });

  final Accessory estante;
  final Map<String, String> puestos;
  final bool editable;

  @override
  State<_EstanteVentana> createState() => _EstanteVentanaState();
}

class _EstanteVentanaState extends State<_EstanteVentana> {
  late Map<String, String> _puestos = Map.of(widget.puestos);
  bool _guardando = false;

  AppState get _app => AppScope.of(context);

  bool _tengo(String id) => (_app.ownedAccessories[id] ?? 0) > 0;

  Future<void> _guardar(Map<String, String> nuevos) async {
    final antes = _puestos;
    setState(() {
      _puestos = nuevos;
      _guardando = true;
    });
    try {
      await _app.updateMascotLook(accessories: nuevos);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'estante.guardar');
      if (mounted) {
        setState(() => _puestos = antes);
        showGameToast(context, 'No se pudo guardar. Revisa tu conexión.');
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _tocar(int i, Accessory? tesoro) async {
    if (tesoro != null) {
      final sacar = await mostrarFichaAccesorio(
        context,
        tesoro,
        tengo: _tengo(tesoro.id),
        accion: widget.editable ? 'Sacar del estante' : null,
      );
      if (sacar && widget.editable && mounted) {
        await _guardar({..._puestos}..remove(claveTesoro(i)));
      }
      return;
    }
    if (!widget.editable) return;
    final elegido = await _elegirTesoro();
    if (elegido == null || !mounted) return;
    final nuevos = {..._puestos}
      ..removeWhere((k, v) => k.startsWith('tesoro:') && v == elegido.id)
      ..[claveTesoro(i)] = elegido.id;
    await _guardar(nuevos);
  }

  /// Los cajones: todos los tesoros, primero los propios. Los que faltan se
  /// ven apagados y al tocarlos dicen cómo se consiguen.
  Future<Accessory?> _elegirTesoro() async {
    final catalog = AccessoryCatalog.cached;
    if (catalog == null) return null;
    final tesoros = [
      for (final s in catalog.deModo(ModoSeccion.tesoro))
        ...catalog.items.where((a) => a.slot == s.id),
    ]..sort((a, b) => (_tengo(b.id) ? 1 : 0).compareTo(_tengo(a.id) ? 1 : 0));
    return showModalBottomSheet<Accessory>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: tesoros.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Todavía no hay tesoros.'),
              )
            : GridView.count(
                crossAxisCount: 4,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  for (final t in tesoros)
                    _Casilla(
                      tesoro: t,
                      tengo: _tengo(t.id),
                      onTap: () async {
                        if (_tengo(t.id)) {
                          Navigator.of(ctx).pop(t);
                        } else {
                          await mostrarFichaAccesorio(ctx, t, tengo: false);
                        }
                      },
                    ),
                ],
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.estante;
    final total = e.lugares?.total ?? 6;
    final columnas = (e.lugares?.columnas ?? 3).clamp(2, 4);
    final puestos = tesorosPuestos(_puestos);
    final catalog = AccessoryCatalog.cached;
    final playful = AppStyleData.of(context).isPlayful;
    final llenos = puestos.keys.where((i) => i < total).length;
    final ventana = Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: const Color(0xFFFFFBF3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Arriba: el estante solo como ícono chiquito y cuántos lugares.
            Row(
              children: [
                SizedBox(
                  width: 44,
                  height: 44,
                  child: GameImage(e.icono, filterQuality: FilterQuality.high),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        '$llenos de $total lugares',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (_guardando)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (!widget.editable && llenos == 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Todavía no puso tesoros.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              Flexible(
                child: GridView.count(
                  shrinkWrap: true,
                  crossAxisCount: columnas,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.95,
                  children: [
                    for (var i = 0; i < total; i++)
                      if (widget.editable || puestos[i] != null)
                        _Lugar(
                          tesoro: puestos[i] == null
                              ? null
                              : catalog?.byId(puestos[i]!),
                          editable: widget.editable,
                          onTap: () => unawaited(
                            _tocar(
                              i,
                              puestos[i] == null
                                  ? null
                                  : catalog?.byId(puestos[i]!),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            if (widget.editable) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1D2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        llenos >= total
                            ? '¡Está lleno! Consigue un estante más grande '
                                  'para mostrar más tesoros.'
                            : 'Cuando tengas más tesoros, puedes conseguir '
                                  'un estante más grande.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        unawaited(IrA.ir('tienda'));
                      },
                      child: const Text('Ver estantes'),
                    ),
                  ],
                ),
              ),
            ],
            Align(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cerrar'),
              ),
            ),
          ],
        ),
      ),
    );
    // La primera vez, una ayuda que explica qué es (guias.json → «estante»).
    return widget.editable
        ? AyudaAlEntrar(clave: 'estante', flotante: true, child: ventana)
        : ventana;
  }
}

/// Un lugar del estante: una tarjetita con el tesoro y su nombre, o vacío.
class _Lugar extends StatelessWidget {
  const _Lugar({
    required this.tesoro,
    required this.editable,
    required this.onTap,
  });

  final Accessory? tesoro;
  final bool editable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = tesoro;
    return Semantics(
      button: true,
      label: t?.name ?? 'Lugar vacío',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: t == null ? const Color(0xFFF4EFE6) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: t == null
                  ? const Color(0xFFE3DCCF)
                  : PlayfulColors.outline.withValues(alpha: 0.25),
              width: 1.5,
            ),
          ),
          child: t == null
              ? Icon(
                  Icons.add_rounded,
                  size: 30,
                  color: AppColors.textSecondary.withValues(alpha: 0.6),
                )
              : Column(
                  children: [
                    Expanded(
                      child: GameImage(
                        t.icono,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextoUnaLinea(
                      t.name,
                      estilo: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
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

class _Casilla extends StatelessWidget {
  const _Casilla({
    required this.tesoro,
    required this.tengo,
    required this.onTap,
  });

  final Accessory tesoro;
  final bool tengo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tesoro.name,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F4EE),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE3DED3)),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Opacity(opacity: tengo ? 1 : 0.35, child: GameImage(tesoro.icono)),
            if (!tengo)
              Align(
                alignment: Alignment.topRight,
                child: Icon(
                  Icons.lock_rounded,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
