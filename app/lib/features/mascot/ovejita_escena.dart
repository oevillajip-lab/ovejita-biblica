import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import 'mascot_avatar.dart';
import 'puppet/puppet_rig.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../tesoros/boton_tesoros.dart';
import '../tesoros/tesoros_datos.dart';

/// La ovejita con sus cosas: al lado, el botoncito Tesoros (en el perfil) y
/// lo que tiene en el suelo. Si su personaje tiene piezas de espaldas, se da
/// vuelta al deslizarla de costado.
///
/// Dónde va cada cosa sale de secciones.json (campo "escena" de las
/// secciones medalla y suelo), así que se acomoda sin compilar.
class OvejitaEscena extends StatefulWidget {
  const OvejitaEscena({
    super.key,
    required this.characterId,
    required this.accessories,
    this.mood = MascotMood.idle,
    this.size = 180,
    this.onTapOvejita,
    this.tesoros,
    this.nombreDueno,
  });

  final String characterId;
  final Map<String, String> accessories;
  final MascotMood mood;

  /// Ancho de la ovejita.
  final double size;

  final VoidCallback? onTapOvejita;

  /// Lo que ganó el dueño de esta ovejita (medallas y tesoros). Si se pasa y
  /// tiene algo, aparece el botoncito Tesoros al lado. El inicio y el Armario
  /// no lo pasan: ahí no hace falta.
  final TesorosDe? tesoros;

  /// Nombre del jugador cuando no es la ovejita propia: se usa para titular
  /// sus tesoros («Tesoros de Beto»).
  final String? nombreDueno;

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
    // El botoncito Tesoros usa el lugar de la sección «medalla» (secciones.json).
    final tesoros = widget.tesoros;
    final secTesoros = tesoros == null || tesoros.vacio
        ? null
        : catalog?.seccion(seccionMedalla);
    final suelo = _de(ModoSeccion.suelo);
    final secSuelo = suelo == null ? null : catalog?.seccionDe(suelo);
    final s = widget.size;
    final altoOvejita = s * 1220 / 900;

    // Ancho total: la ovejita, más lo que asome lo del suelo.
    final anchoSuelo = secSuelo == null
        ? 0.0
        : s * secSuelo.num_('ancho', 0.38);
    // El botoncito puede quedar afuera de la ovejita: el ancho lo incluye
    // para que se pueda tocar.
    final boton = secTesoros == null ? null : _medidaBoton(secTesoros, s);
    final ancho = [
      s,
      s + 2 * anchoSuelo * 0.6,
      if (boton != null) s + 2 * math.max(0.0, boton.lado / 2 - s * boton.x),
    ].reduce(math.max);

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
          Positioned(
            left: (ancho - s) / 2,
            bottom: 0,
            width: s,
            height: altoOvejita,
            child: ovejita,
          ),
          if (suelo != null && secSuelo != null)
            _suelo(suelo, secSuelo, ancho, anchoSuelo, s),
          if (tesoros != null && secTesoros != null)
            _botonTesoros(tesoros, secTesoros, boton!, ancho, s, altoOvejita),
        ],
      ),
    );
  }

  /// Tamaño del íconito (boton: veces el ancho de la ovejita, entre
  /// boton_min y boton_max) y dónde va su centro (x: veces el ancho de la
  /// ovejita desde su borde; negativo = afuera).
  ({double lado, double x}) _medidaBoton(AccessorySlot sec, double s) {
    final min = sec.num_('boton_min', 36);
    final max = math.max(min, sec.num_('boton_max', 72));
    return (
      lado: (s * sec.num_('boton', 0.24)).clamp(min, max),
      x: sec.num_('x', 0.1),
    );
  }

  /// El botoncito Tesoros, al lado de la ovejita. Tamaño y lado:
  /// secciones.json → medalla → escena ("boton", "x", "lado", "alto").
  Widget _botonTesoros(
    TesorosDe tesoros,
    AccessorySlot sec,
    ({double lado, double x}) medida,
    double ancho,
    double s,
    double altoOv,
  ) {
    final izquierda = sec.escena['lado'] != 'der';
    final margen = (ancho - s) / 2 + s * medida.x - medida.lado / 2;
    return Positioned(
      left: izquierda ? margen : null,
      right: izquierda ? null : margen,
      bottom: altoOv * sec.num_('alto', 0.34),
      width: medida.lado,
      height: medida.lado,
      child: BotonTesoros(
        tesoros: tesoros,
        lado: medida.lado,
        nombreDueno: widget.nombreDueno,
      ),
    );
  }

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
      child: BotonServidor(
        id: 'mascot.ovejita_escena.toque_toque_2',
        child: GestureDetector(
          onTap: () => _verFicha(a),
          child: GameImage(a.icono),
        ),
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
