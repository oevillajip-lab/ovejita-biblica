import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/accessories/estantes.dart';
import '../../core/app_scope.dart';
import '../../core/app_state.dart';
import '../../core/errores/errores.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/destinos/destinos.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/diseno.dart';
import '../../core/ui/game_image.dart';
import '../wardrobe/ficha_accesorio.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/ui/icono_juego.dart';

/// Abre los estantes: no se dibuja el mueble, se ve lo que hay dentro en
/// tarjetitas, una hoja por estante (del más chico al más grande). Se toca
/// cada tesoro para saber qué es; si es el propio ([editable]), se eligen
/// los tesoros de los cajones para cada lugar.
Future<void> abrirEstante(
  BuildContext context, {
  required List<Accessory> estantes,
  required Map<String, String> puestos,
  bool editable = false,
}) => showDialog<void>(
  context: context,
  builder: (_) =>
      _EstanteVentana(estantes: estantes, puestos: puestos, editable: editable),
);

class _EstanteVentana extends StatefulWidget {
  const _EstanteVentana({
    required this.estantes,
    required this.puestos,
    required this.editable,
  });

  final List<Accessory> estantes;
  final Map<String, String> puestos;
  final bool editable;

  @override
  State<_EstanteVentana> createState() => _EstanteVentanaState();
}

class _EstanteVentanaState extends State<_EstanteVentana> {
  late Map<String, String> _puestos = Map.of(widget.puestos);
  bool _guardando = false;
  final _hojas = PageController();
  int _hoja = 0;

  @override
  void dispose() {
    _hojas.dispose();
    super.dispose();
  }

  Map<String, Map<int, String>> get _porEstante => Estantes.porEstante(
    _puestos,
    viejo: _puestos['estante'] ?? widget.estantes.firstOrNull?.id,
  );

  AppState get _app => AppScope.of(context);

  bool _tengo(String id) => (_app.ownedAccessories[id] ?? 0) > 0;

  Future<void> _guardar(Map<String, String> sinOrdenar) async {
    final nuevos = Estantes.normalizar(sinOrdenar, widget.estantes);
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
        showGameToast(
          context,
          Interfaz.t(
            'mascot.estante_ventana.no_se_pudo_guardar_revisa_tu',
            'No se pudo guardar. Revisa tu conexión.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _tocar(String estante, int i, Accessory? tesoro) async {
    if (tesoro != null) {
      final sacar = await mostrarFichaAccesorio(
        context,
        tesoro,
        tengo: _tengo(tesoro.id),
        accion: widget.editable
            ? Interfaz.t(
                'mascot.estante_ventana.sacar_del_estante',
                'Sacar del estante',
              )
            : null,
      );
      if (sacar && widget.editable && mounted) {
        await _guardar(
          {..._puestos}
            ..removeWhere((k, v) => k.startsWith('tesoro:') && v == tesoro.id),
        );
      }
      return;
    }
    if (!widget.editable) return;
    final elegido = await _elegirTesoro();
    if (elegido == null || !mounted) return;
    // Pasa todo a la clave nueva y pone el elegido en su lugar.
    final nuevos = Estantes.normalizar(_puestos, widget.estantes)
      ..removeWhere((k, v) => k.startsWith('tesoro:') && v == elegido.id)
      ..[Estantes.clave(estante, i)] = elegido.id;
    await _guardar(nuevos);
  }

  /// Los cajones: todos los tesoros, primero los propios. Los que faltan se
  /// ven apagados y al tocarlos dicen cómo se consiguen.
  Future<Accessory?> _elegirTesoro() async {
    final catalog = AccessoryCatalog.cached;
    if (catalog == null) return null;
    final tesoros = [
      for (final s in catalog.deModo(ModoSeccion.tesoro))
        // Las medallas se ganan y se ven en su ventana: no son tesoros.
        if (s.id != seccionMedalla)
          ...catalog.items.where((a) => a.slot == s.id),
    ]..sort((a, b) => (_tengo(b.id) ? 1 : 0).compareTo(_tengo(a.id) ? 1 : 0));
    return showModalBottomSheet<Accessory>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: tesoros.isEmpty
            ? Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  Interfaz.t(
                    'mascot.estante_ventana.todavia_no_hay_tesoros',
                    'Todavía no hay tesoros.',
                  ),
                ),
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
    final estantes = widget.estantes;
    final por = _porEstante;
    final catalog = AccessoryCatalog.cached;
    final playful = AppStyleData.of(context).isPlayful;
    final hoja = _hoja.clamp(0, estantes.length - 1);
    final e = estantes[hoja];
    final total = e.lugares?.total ?? 0;
    final llenos = (por[e.id] ?? const {}).keys.where((i) => i < total).length;
    final todoLleno = estantes.every(
      (x) =>
          (por[x.id] ?? const {}).keys
              .where((i) => i < (x.lugares?.total ?? 0))
              .length >=
          (x.lugares?.total ?? 0),
    );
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
            // Arriba: el estante de esta hoja, chiquito, y cuántos lugares.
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
                      TextoUnaLinea(
                        e.name,
                        estilo: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        estantes.length > 1
                            ? Interfaz.f(
                                'mascot.estante_ventana.de_lugares_hoja_de',
                                '{1} de {2} lugares · hoja {3} de {4}',
                                [llenos, total, hoja + 1, estantes.length],
                              )
                            : Interfaz.f(
                                'mascot.estante_ventana.de_lugares',
                                '{1} de {2} lugares',
                                [llenos, total],
                              ),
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
            SizedBox(
              height: 300,
              child: PageView(
                controller: _hojas,
                onPageChanged: (i) => setState(() => _hoja = i),
                children: [
                  for (final x in estantes)
                    _Hoja(
                      estante: x,
                      puestos: por[x.id] ?? const {},
                      editable: widget.editable,
                      catalog: catalog,
                      onTap: (i, t) => unawaited(_tocar(x.id, i, t)),
                    ),
                ],
              ),
            ),
            if (estantes.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < estantes.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == hoja ? 18 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == hoja
                              ? PlayfulColors.orange
                              : const Color(0xFFE3DCCF),
                          borderRadius: BorderRadius.circular(4),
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
                        todoLleno
                            ? Interfaz.t(
                                'mascot.estante_ventana.se_lleno_consigue_otro_estante_para',
                                '¡Se llenó! Consigue otro estante para mostrar más tesoros.',
                              )
                            : Interfaz.t(
                                'mascot.estante_ventana.cuando_tengas_mas_tesoros_puedes_conseguir',
                                'Cuando tengas más tesoros, puedes conseguir otro estante.',
                              ),
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    BotonServidor(
                      id: 'mascot.estante_ventana.ver_estantes',
                      child: TextButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          unawaited(Destinos.ir('tienda'));
                        },
                        child: Text(
                          Interfaz.t(
                            'mascot.estante_ventana.ver_estantes_2',
                            'Ver estantes',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Align(
              child: BotonServidor(
                id: 'mascot.estante_ventana.cerrar',
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    Interfaz.t('mascot.estante_ventana.cerrar_2', 'Cerrar'),
                  ),
                ),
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

/// Una hoja: los lugares de un estante en tarjetitas. Si no es el propio,
/// solo los que tienen tesoro.
class _Hoja extends StatelessWidget {
  const _Hoja({
    required this.estante,
    required this.puestos,
    required this.editable,
    required this.catalog,
    required this.onTap,
  });

  final Accessory estante;
  final Map<int, String> puestos;
  final bool editable;
  final AccessoryCatalog? catalog;
  final void Function(int lugar, Accessory? tesoro) onTap;

  @override
  Widget build(BuildContext context) {
    final total = estante.lugares?.total ?? 0;
    final columnas = (estante.lugares?.columnas ?? 3).clamp(2, 4);
    final lugares = [
      for (var i = 0; i < total; i++)
        if (editable || puestos[i] != null) i,
    ];
    if (lugares.isEmpty) {
      return Center(
        child: Text(
          Interfaz.t(
            'mascot.estante_ventana.todavia_no_hay_tesoros_aqui',
            'Todavía no hay tesoros aquí.',
          ),
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }
    return GridView.count(
      crossAxisCount: columnas,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 0.95,
      children: [
        for (final i in lugares)
          () {
            final t = puestos[i] == null ? null : catalog?.byId(puestos[i]!);
            return _Lugar(tesoro: t, onTap: () => onTap(i, t));
          }(),
      ],
    );
  }
}

/// Un lugar del estante: una tarjetita con el tesoro y su nombre, o vacío.
class _Lugar extends StatelessWidget {
  const _Lugar({required this.tesoro, required this.onTap});

  final Accessory? tesoro;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = tesoro;
    return Semantics(
      button: true,
      label:
          t?.name ??
          Interfaz.t('mascot.estante_ventana.lugar_vacio', 'Lugar vacío'),
      child: BotonServidor(
        id: 'mascot.estante_ventana.toque_toque',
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
    child: BotonServidor(
      id: 'mascot.estante_ventana.toque_toque_2',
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
              Opacity(
                opacity: tengo ? 1 : 0.35,
                child: GameImage(tesoro.icono),
              ),
              if (!tengo)
                Align(
                  alignment: Alignment.topRight,
                  child: const IconoJuego(IconoJuego.candado, size: 22),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
