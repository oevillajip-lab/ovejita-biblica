import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/accessories/estantes.dart';
import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/disposicion/diseno_datos.dart';
import '../../core/ui/game_image.dart';
import 'boton_medallas.dart';
import 'estante_ventana.dart';
import 'mascot_avatar.dart';
import 'puppet/puppet_rig.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// La ovejita con sus cosas: al lado, el estante como un íconito que se
/// toca para ver los tesoros, y lo que tiene en el suelo. Si su personaje tiene piezas de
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
    this.medallas,
    this.conMedallas = true,
    this.nombreDueno,
  });

  final String characterId;
  final Map<String, String> accessories;
  final MascotMood mood;

  /// Ancho de la ovejita.
  final double size;

  /// Es la propia: en el estante se eligen los tesoros.
  final bool editable;
  final VoidCallback? onTapOvejita;

  /// Las medallas del dueño de esta ovejita. En un perfil ajeno las manda el
  /// servidor (perfil_jugador → 'medallas'); si es la propia y no se pasan,
  /// salen de lo que uno tiene.
  final List<Accessory>? medallas;

  /// Muestra el íconito de las medallas. El inicio no lo pone: viven en el
  /// Armario y en el perfil.
  final bool conMedallas;

  /// Nombre del jugador cuando no es la ovejita propia: se usa para titular
  /// sus medallas («Medallas de Beto»).
  final String? nombreDueno;

  @override
  State<OvejitaEscena> createState() => _OvejitaEscenaState();
}

/// La sección del armario donde viven las medallas: invisible, porque no se
/// eligen ni se ponen.
const _seccionMedalla = 'medalla';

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
    // Estantes: los propios (si es la del jugador) o los que se ven puestos.
    final dueno = widget.editable ? AppScope.maybeOf(context) : null;
    final estantes = catalog == null
        ? const <Accessory>[]
        : dueno != null
        ? Estantes.propios(catalog, dueno.ownedAccessories)
        : Estantes.deOtro(catalog, widget.accessories);
    // El servidor puede esconder el íconito (diseno.json → inicio.ocultar).
    final estante = DisenoDatos.instancia.value.ocultar.contains('estante')
        ? null
        : estantes.lastOrNull;
    // Medallas: las que mandó el servidor (perfil ajeno) o las propias.
    final medallas = !widget.conMedallas
        ? const <Accessory>[]
        : widget.medallas ??
              (catalog == null || dueno == null
                  ? const <Accessory>[]
                  : [
                      for (final a in catalog.items)
                        if (a.slot == _seccionMedalla &&
                            (dueno.ownedAccessories[a.id] ?? 0) > 0)
                          a,
                    ]);
    final secMedalla = medallas.isEmpty
        ? null
        : catalog?.seccion(_seccionMedalla);
    final suelo = _de(ModoSeccion.suelo);
    final secEstante = estante == null ? null : catalog?.seccionDe(estante);
    final secSuelo = suelo == null ? null : catalog?.seccionDe(suelo);
    final s = widget.size;
    final altoOvejita = s * 1220 / 900;

    // Ancho total: la ovejita, más lo que asome lo del suelo.
    final anchoSuelo = secSuelo == null
        ? 0.0
        : s * secSuelo.num_('ancho', 0.38);
    // El íconito del estante puede quedar afuera de la ovejita: el ancho lo
    // incluye para que se pueda tocar.
    final boton = secEstante == null ? null : _medidaBoton(secEstante, s);
    final botonMed = secMedalla == null ? null : _medidaBoton(secMedalla, s);
    final ancho = [
      s,
      s + 2 * anchoSuelo * 0.6,
      // Los íconitos de los costados también tienen que entrar, o no se
      // pueden tocar.
      if (boton != null) s + 2 * math.max(0.0, boton.lado / 2 - s * boton.x),
      if (botonMed != null)
        s + 2 * math.max(0.0, botonMed.lado / 2 - s * botonMed.x),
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
          if (estante != null && secEstante != null)
            _botonEstante(estantes, secEstante, boton!, ancho, s, altoOvejita),
          if (secMedalla != null)
            _botonMedallas(
              medallas,
              secMedalla,
              botonMed!,
              ancho,
              s,
              altoOvejita,
            ),
        ],
      ),
    );
  }

  /// El estante es siempre un íconito al lado de la ovejita (nunca el mueble
  /// grande): el del estante más caro que tiene, con cuántos tesoros hay.
  /// Solo aparece si tiene alguno. Tamaño y lado: secciones.json → estante →
  /// escena ("boton", "lado", "alto").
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

  /// Dónde va el íconito de las medallas (el botón se dibuja solo). Tamaño
  /// y lado salen de secciones.json → medalla → escena, así que se acomoda
  /// sin compilar.
  Widget _botonMedallas(
    List<Accessory> medallas,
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
      child: BotonMedallas(
        medallas: medallas,
        lado: medida.lado,
        nombreDueno: widget.nombreDueno,
      ),
    );
  }

  Widget _botonEstante(
    List<Accessory> estantes,
    AccessorySlot sec,
    ({double lado, double x}) medida,
    double ancho,
    double s,
    double altoOv,
  ) {
    final lado = medida.lado;
    final izquierda = sec.escena['lado'] != 'der';
    final margen = (ancho - s) / 2 + s * medida.x - lado / 2;
    final e = estantes.last;
    final cuantos = Estantes.cuantos(widget.accessories);
    final playful = AppStyleData.of(context).isPlayful;
    return Positioned(
      left: izquierda ? margen : null,
      right: izquierda ? null : margen,
      bottom: altoOv * sec.num_('alto', 0.12),
      width: lado,
      height: lado,
      child: Semantics(
        button: true,
        label: Interfaz.f(
          'mascot.ovejita_escena.estante_de_tesoros',
          'Estante de tesoros: {1}',
          [cuantos],
        ),
        child: BotonServidor(
          id: 'mascot.ovejita_escena.toque_toque',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => unawaited(
              abrirEstante(
                context,
                estantes: estantes,
                puestos: widget.accessories,
                editable: widget.editable,
              ),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  // Como los botones redondos del juego (mismo borde y color
                  // según el estilo elegido).
                  child: Container(
                    padding: EdgeInsets.all(lado * 0.14),
                    decoration: BoxDecoration(
                      color: playful ? PlayfulColors.yellow : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: playful
                            ? PlayfulColors.outline
                            : AppColors.goldSoft,
                        width: playful ? 3 : 1,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33000000),
                          blurRadius: 6,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: GameImage(
                      e.icono,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
                if (cuantos > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: PlayfulColors.orange,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Text(
                        '$cuantos',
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
        ),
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
