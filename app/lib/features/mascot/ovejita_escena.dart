import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import 'estante_ventana.dart';
import 'mascot_avatar.dart';
import 'puppet/puppet_rig.dart';

/// La ovejita con sus cosas: el estante de fondo con sus tesoros, lo que
/// tiene en el suelo al lado y ella delante. Si su personaje tiene piezas de
/// espaldas, se da vuelta al deslizarla de costado.
///
/// Dónde va cada cosa sale de secciones.json (campo "escena" de las
/// secciones de modo estante y suelo), así que se acomoda sin compilar.
class OvejitaEscena extends StatefulWidget {
  const OvejitaEscena({
    super.key,
    required this.characterId,
    required this.accessories,
    this.mood = MascotMood.idle,
    this.size = 180,
    this.editable = false,
    this.onTapOvejita,
  });

  final String characterId;
  final Map<String, String> accessories;
  final MascotMood mood;

  /// Ancho de la ovejita.
  final double size;

  /// Es la propia: en el estante se eligen los tesoros.
  final bool editable;
  final VoidCallback? onTapOvejita;

  @override
  State<OvejitaEscena> createState() => _OvejitaEscenaState();
}

class _OvejitaEscenaState extends State<OvejitaEscena>
    with SingleTickerProviderStateMixin {
  late final AnimationController _giro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  bool _deEspaldas = false;
  bool _puedeGirar = false;
  StreamSubscription<void>? _cambios;

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
    _cambios = AccessoryCatalog.cambios.stream.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(OvejitaEscena old) {
    super.didUpdateWidget(old);
    if (old.characterId != widget.characterId) unawaited(_cargar());
  }

  Future<void> _cargar() async {
    final rig = await PuppetRig.load(widget.characterId);
    await AccessoryCatalog.load();
    if (mounted) setState(() => _puedeGirar = rig.tieneEspalda);
  }

  @override
  void dispose() {
    _cambios?.cancel();
    _giro.dispose();
    super.dispose();
  }

  /// Media vuelta: se achica de costado, cambia de lado y vuelve.
  Future<void> _darVuelta() async {
    if (!_puedeGirar || _giro.isAnimating) return;
    await _giro.animateTo(0.5, curve: Curves.easeIn);
    if (!mounted) return;
    setState(() => _deEspaldas = !_deEspaldas);
    await _giro.animateTo(1, curve: Curves.easeOut);
    _giro.value = 0;
  }

  Accessory? _de(ModoSeccion modo) {
    final catalog = AccessoryCatalog.cached;
    if (catalog == null) return null;
    for (final id in widget.accessories.values) {
      final a = catalog.byId(id);
      if (a != null && catalog.seccionDe(a).modo == modo) return a;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final catalog = AccessoryCatalog.cached;
    final estante = _de(ModoSeccion.estante);
    final suelo = _de(ModoSeccion.suelo);
    final secEstante = estante == null ? null : catalog?.seccionDe(estante);
    final secSuelo = suelo == null ? null : catalog?.seccionDe(suelo);
    final s = widget.size;
    final altoOvejita = s * 1220 / 900;

    // Ancho total: la ovejita, más lo que asome el estante o el suelo.
    final anchoEstante = secEstante == null
        ? 0.0
        : s * secEstante.num_('ancho', 1.25);
    final anchoSuelo = secSuelo == null
        ? 0.0
        : s * secSuelo.num_('ancho', 0.38);
    final ancho = math.max(math.max(s, anchoEstante), s + 2 * anchoSuelo * 0.6);

    final ovejita = AnimatedBuilder(
      animation: _giro,
      builder: (context, child) => Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(
          math.max(0.02, (1 - 2 * _giro.value).abs()),
          1,
          1,
        ),
        child: child,
      ),
      child: GestureDetector(
        onTap: widget.onTapOvejita,
        onHorizontalDragEnd: _puedeGirar ? (_) => _darVuelta() : null,
        child: MascotAvatar(
          characterId: widget.characterId,
          mood: widget.mood,
          accessories: widget.accessories,
          size: s,
          deEspaldas: _deEspaldas,
        ),
      ),
    );

    return SizedBox(
      width: ancho,
      height: altoOvejita,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          if (estante != null && secEstante != null)
            _estante(estante, secEstante, anchoEstante, altoOvejita),
          Positioned(
            left: (ancho - s) / 2,
            bottom: 0,
            width: s,
            height: altoOvejita,
            child: ovejita,
          ),
          if (suelo != null && secSuelo != null)
            _suelo(suelo, secSuelo, ancho, anchoSuelo, s),
        ],
      ),
    );
  }

  Widget _estante(Accessory e, AccessorySlot sec, double w, double altoOv) {
    final h = w * e.height / e.width;
    final altoMax = altoOv * sec.num_('alto_max', 0.9);
    final escala = h > altoMax ? altoMax / h : 1.0;
    final ww = w * escala;
    final hh = h * escala;
    final lugares = e.lugares;
    final puestos = tesorosPuestos(widget.accessories);
    final catalog = AccessoryCatalog.cached;
    return Positioned(
      // Apoyado un poco por encima de los pies, detrás de la ovejita.
      bottom: altoOv * sec.num_('abajo', 0.18),
      width: ww,
      height: hh,
      child: Semantics(
        button: true,
        label: 'Estante de tesoros',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            unawaited(
              abrirEstante(
                context,
                estante: e,
                puestos: widget.accessories,
                editable: widget.editable,
              ),
            );
          },
          child: Opacity(
            opacity: sec.num_('opacidad', 1),
            child: Stack(
              children: [
                Positioned.fill(child: GameImage(e.icono)),
                if (lugares != null)
                  for (final p in puestos.entries)
                    if (p.key < lugares.total)
                      if (catalog?.byId(p.value) case final t?)
                        _tesoro(lugares.lugar(p.key), Size(ww, hh), t),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tesoro(
    ({double x, double y, double w, double h}) c,
    Size s,
    Accessory t,
  ) => Positioned(
    left: c.x * s.width,
    top: c.y * s.height,
    width: c.w * s.width,
    height: c.h * s.height,
    child: Padding(
      padding: EdgeInsets.all(c.w * s.width * 0.08),
      child: GameImage(t.icono),
    ),
  );

  Widget _suelo(
    Accessory a,
    AccessorySlot sec,
    double ancho,
    double w,
    double s,
  ) {
    final h = w * a.height / a.width;
    final izquierda = sec.escena['lado'] == 'izq';
    final margen = (ancho - s) / 2 - w * sec.num_('dentro', 0.35);
    return Positioned(
      left: izquierda ? margen : null,
      right: izquierda ? null : margen,
      bottom: s * sec.num_('abajo', 0.02),
      width: w,
      height: h,
      child: GestureDetector(
        onTap: () => _verFicha(a),
        child: GameImage(a.icono),
      ),
    );
  }

  void _verFicha(Accessory a) {
    unawaited(
      showGameDialog(
        context,
        title: a.name,
        message: a.texto.isEmpty ? a.name : a.texto,
        picture: SizedBox(height: 110, child: GameImage(a.icono)),
      ),
    );
  }
}
