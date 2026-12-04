import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/app_scope.dart';
import '../../core/app_state.dart';
import '../../core/errores/errores.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/game_dialog.dart';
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

/// Abre el estante en grande, como el álbum: se ven los tesoros y se puede
/// tocar cada uno para saber qué es. Si es el propio ([editable]), se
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
    final lugares = e.lugares;
    final puestos = tesorosPuestos(_puestos);
    final catalog = AccessoryCatalog.cached;
    final playful = AppStyleData.of(context).isPlayful;
    final seccion = catalog?.seccion(e.slot);
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              e.name,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            if (widget.editable && (seccion?.texto.isNotEmpty ?? false))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  seccion!.texto,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            const SizedBox(height: 12),
            Flexible(
              child: InteractiveViewer(
                maxScale: 3,
                child: AspectRatio(
                  aspectRatio: e.width / e.height,
                  child: LayoutBuilder(
                    builder: (context, box) => Stack(
                      children: [
                        Positioned.fill(child: GameImage(e.icono)),
                        if (lugares != null)
                          for (var i = 0; i < lugares.total; i++)
                            _lugar(
                              i,
                              lugares,
                              box.biggest,
                              puestos[i] == null
                                  ? null
                                  : catalog?.byId(puestos[i]!),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_guardando)
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cerrar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _lugar(int i, EstanteLugares l, Size s, Accessory? tesoro) {
    final c = l.lugar(i);
    // El tesoro ocupa casi todo su hueco, apoyado abajo.
    return Positioned(
      left: c.x * s.width,
      top: c.y * s.height,
      width: c.w * s.width,
      height: c.h * s.height,
      child: Semantics(
        button: true,
        label: tesoro?.name ?? 'Lugar vacío',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => unawaited(_tocar(i, tesoro)),
          child: Padding(
            padding: EdgeInsets.all(c.w * s.width * 0.08),
            child: tesoro != null
                ? GameImage(tesoro.icono, fit: BoxFit.contain)
                : widget.editable
                ? Icon(
                    Icons.add_circle_outline_rounded,
                    color: Colors.white.withValues(alpha: 0.7),
                  )
                : const SizedBox.shrink(),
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
