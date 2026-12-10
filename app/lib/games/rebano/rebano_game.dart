import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/content/juegos_datos.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/resources/recursos.dart';
import '../../core/sound/sonidos.dart';
import '../../features/mascot/mascot_avatar.dart';
import '../comun/game_kit.dart';
import '../comun/marcador.dart';
import '../comun/side_sheep.dart';
import '../../core/interfaz/interfaz.dart';

part 'partes/movimiento.dart';
part 'partes/partida.dart';
part 'partes/piezas.dart';
part 'widgets/controles.dart';

/// Junta tu rebaño (Lucas 15:4-6). Con el joystick de la izquierda mueves a
/// tu ovejita por el pasto. Las ovejas perdidas entran corriendo y se
/// escapan de ti. Cuando estás cerca, la oveja brilla: mantén el botón de la
/// derecha hasta que se llene el anillo y queda juntada; desde ahí te sigue
/// en fila. Con todas juntas aparece el corral: entras y ellas entran
/// detrás. Siempre son 3 niveles por partida.
///
/// En un desafío es un minuto con ovejas sin fin (las mismas para los dos
/// jugadores): gana el que junta más.
class RebanoGame extends StatefulWidget {
  const RebanoGame({
    super.key,
    required this.ageLevel,
    required this.startLevel,
    required this.onRun,
    this.showIntro = true,
    this.lampara = false,
    this.semilla,
    this.segundosDesafio = 60,
    this.onDesafio,
  });

  /// El servidor sorteó una lamparita para esta partida: aparece una vez.
  final bool lampara;

  final int ageLevel;
  final int startLevel;
  final RunFinished onRun;
  final bool showIntro;

  /// Desafío: las mismas ovejas para los dos jugadores.
  final int? semilla;

  /// Duración del desafío.
  final int segundosDesafio;

  /// Si está, es un desafío: termina con las ovejas juntadas.
  final DesafioTerminado? onDesafio;

  @override
  State<RebanoGame> createState() => _RebanoGameState();
}

class _RebanoGameState extends State<RebanoGame>
    with SingleTickerProviderStateMixin {
  /// Para las partes que están en otros archivos
  /// (setState solo se puede llamar desde la propia clase).
  void _redibujar(VoidCallback cambio) => setState(cambio);

  late final Ticker _ticker = createTicker(_tick);

  /// Las ovejas que salen (posición y color): con semilla en un desafío.
  late final math.Random _rnd = math.Random(widget.semilla);

  /// Lo que depende de cómo juega cada uno (escapes, premios).
  final _vivo = math.Random();
  Size _size = Size.zero;
  Duration _last = Duration.zero;

  bool _intro = true, _over = false;
  double _clock = 0;
  double _timeLeft = 0;
  int _espigas = 0, _lamps = 0;
  bool _lamparaSalio = false;
  String? _banner;
  double _bannerT = 0;

  // Niveles de la partida (siempre 3).
  static const _niveles = 3;
  int _nivel = 0;
  int _meta = 4;
  int _porEntrar = 0;
  double _entraEn = 0;
  int _juntadas = 0; // en este nivel (o en todo el desafío)

  /// Desafío: milisegundos en que se juntó la última oveja (desempata).
  int _ultimaMs = 0;

  Offset _ovi = const Offset(0.5, 0.7);
  double _cara = 1;
  bool _moviendo = false;
  final List<Offset> _rastro = [];
  final List<_Oveja> _ovejas = [];
  final List<_Premio> _premios = [];
  double _premioEn = 3;

  // Controles.
  int? _dedoJoy, _dedoBoton;
  Offset _joy = Offset.zero; // -1..1
  bool _apretando = false;
  double _carga = 0; // 0..1
  _Oveja? _cerca;

  // Corral.
  bool _corral = false, _cerrado = false, _adentro = false;
  int _pasoOvi = 0; // 0 va a la puerta, 1 va adentro, 2 quieta
  double _quietaT = 0, _terminaT = -1;

  bool get _desafio => widget.onDesafio != null;

  // Medidas del corral (contenido: juegos.json, rebano.corral).
  double get _corralAncho =>
      JuegosDatos.numero('rebano.corral.ancho', 0.62).clamp(0.3, 0.9);
  double get _corralArriba =>
      JuegosDatos.numero('rebano.corral.arriba', 0.5).clamp(0.4, 0.75);
  static const _corralProp = 253 / 420;

  /// Punto del corral en coordenadas de la pantalla (0..1) a partir de un
  /// punto de la imagen (0..1).
  Offset _enCorral(double ix, double iy) {
    if (_size == Size.zero) return const Offset(0.5, 0.7);
    final ancho = _corralAncho;
    final alto = ancho * _corralProp * _size.width / _size.height;
    return Offset(0.5 - ancho / 2 + ix * ancho, _corralArriba + iy * alto);
  }

  Offset get _puerta => _enCorral(
    JuegosDatos.numero('rebano.corral.puerta_x', 0.65),
    JuegosDatos.numero('rebano.corral.puerta_y', 0.95),
  );

  Offset get _lugarOvi => _enCorral(
    JuegosDatos.numero('rebano.corral.ovi_x', 0.6),
    JuegosDatos.numero('rebano.corral.ovi_y', 0.66),
  );

  double get _corralAbajo => _enCorral(0, 1).dy;

  /// Lugar de cada oveja adentro del corral.
  Offset _lugarAdentro(int i) {
    const cols = 4;
    final col = i % cols, fila = (i ~/ cols) % 3;
    return _enCorral(
      0.38 + col * 0.11 + (fila.isOdd ? 0.05 : 0),
      0.5 + fila * 0.09,
    );
  }

  // Velocidad de la ovejita (las perdidas corren igual), en anchos/segundo.
  double get _velocidad =>
      const [0.34, 0.38, 0.42, 0.44][widget.ageLevel.clamp(0, 3)];

  // Distancias en anchos de pantalla.
  static const _radioEscape = 0.34;
  double get _radioJuntar =>
      const [0.27, 0.25, 0.23, 0.22][widget.ageLevel.clamp(0, 3)];
  double get _tiempoCarga =>
      const [0.8, 1.0, 1.15, 1.25][widget.ageLevel.clamp(0, 3)];

  // Pasto donde se camina.
  static const _minX = 0.05, _maxX = 0.95, _minY = 0.47, _maxY = 0.84;

  @override
  void initState() {
    super.initState();
    if (!widget.showIntro) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  // --- Medidas -------------------------------------------------------------

  Offset _enPasto(Offset p) =>
      Offset(p.dx.clamp(_minX, _maxX), p.dy.clamp(_minY, _maxY));

  // --- Controles -----------------------------------------------------------

  double get _radioJoy => _size.shortestSide * 0.13;
  Offset get _centroJoy =>
      Offset(_radioJoy * 1.5, _size.height - _radioJoy * 1.6);
  double get _radioBoton => _size.shortestSide * 0.12;
  Offset get _centroBoton =>
      Offset(_size.width - _radioBoton * 1.65, _size.height - _radioJoy * 1.6);

  void _dedoMueve(PointerMoveEvent e) {
    if (e.pointer == _dedoJoy) _moverJoy(e.localPosition);
  }

  void _moverJoy(Offset p) {
    final d = (p - _centroJoy) / _radioJoy;
    _joy = d.distance > 1 ? d / d.distance : d;
  }

  // --- Juego ---------------------------------------------------------------

  // --- Dibujo --------------------------------------------------------------

  Widget _at(
    Offset p,
    double size,
    Widget child, {
    double anchorY = 1,
    Key? key,
  }) => Positioned(
    key: key,
    left: p.dx * _size.width - size / 2,
    top: p.dy * _size.height - size * anchorY,
    width: size,
    height: size,
    child: child,
  );

  Widget _flip(double face, Widget child) =>
      face < 0 ? Transform.flip(flipX: true, child: child) : child;

  /// El corral (o solo su frente, que tapa a las ovejas que están adentro).
  Widget _corralImagen({required bool frente}) {
    final ancho = _corralAncho * _size.width;
    final nombre = _cerrado ? 'corral-cerrado' : 'corral-abierto';
    final img = spr(frente ? '$nombre-frente' : nombre, fit: BoxFit.fill);
    return Positioned(
      key: ValueKey(frente ? 'corral-frente' : 'corral'),
      left: (0.5 - _corralAncho / 2) * _size.width,
      top: _corralArriba * _size.height,
      width: ancho,
      height: ancho * _corralProp,
      child: frente
          ? img
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.4, end: 1),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutBack,
              builder: (context, s, ch) => Transform.scale(
                scale: s,
                alignment: Alignment.bottomCenter,
                child: ch,
              ),
              child: img,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.maybeOf(context)?.mascot?.characterId ?? 'ovejita';
    if (_intro) {
      return GameIntro(
        title: Interfaz.t(
          'rebano.rebano_game.la_oveja_perdida',
          'La oveja perdida',
        ),
        reference: Interfaz.t(
          'rebano.rebano_game.lucas_15_4_6',
          'Lucas 15:4-6',
        ),
        story: Interfaz.t(
          'rebano.rebano_game.jesus_conto_que_un_buen_pastor',
          'Jesús contó que un buen pastor deja todo para buscar a cada oveja perdida, y cuando la encuentra se alegra mucho. ¡Ayuda a tu ovejita a juntar todo el rebaño y llevarlo al corral!',
        ),
        level: widget.startLevel,
        art: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            MascotAvatar(characterId: c, mood: MascotMood.happy, size: 120),
            spr('oveja-1', h: 80),
            spr('oveja-crema', h: 70),
          ],
        ),
        tips: [
          (
            Icons.sports_esports_rounded,
            Interfaz.t(
              'rebano.rebano_game.mueve_a_tu_ovejita_con_el',
              'Mueve a tu ovejita con el círculo de la izquierda.',
            ),
          ),
          (
            Icons.touch_app_rounded,
            Interfaz.t(
              'rebano.rebano_game.cerca_de_una_oveja_manten_el',
              'Cerca de una oveja, mantén el botón hasta llenar el anillo.',
            ),
          ),
          (
            Icons.pets_rounded,
            Interfaz.t(
              'rebano.rebano_game.las_ovejas_juntadas_te_siguen_en',
              'Las ovejas juntadas te siguen en fila.',
            ),
          ),
          (
            Icons.home_rounded,
            Interfaz.t(
              'rebano.rebano_game.con_todas_entra_al_corral_son',
              'Con todas, entra al corral. ¡Son 3 niveles!',
            ),
          ),
        ],
        onStart: _start,
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        _size = Size(box.maxWidth, box.maxHeight);
        final w = _size.width;
        final tamOveja = w * 0.14;
        final quieta = _pasoOvi == 2;
        final items = <(double, Widget)>[];

        // Aura de la oveja que se puede juntar.
        final cerca = _cerca;
        if (cerca != null) {
          final latido = 0.5 + 0.5 * math.sin(_clock * 6);
          items.add((
            cerca.pos.dy - 0.0001,
            Positioned(
              key: const ValueKey('aura'),
              left: cerca.pos.dx * w - tamOveja * 0.55,
              top: cerca.pos.dy * _size.height - tamOveja * 0.2,
              width: tamOveja * 1.1,
              height: tamOveja * 0.36,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.rectangle,
                  borderRadius: BorderRadius.all(
                    Radius.elliptical(tamOveja * 0.55, tamOveja * 0.18),
                  ),
                  color: Color.lerp(
                    const Color(0x55FFF3A0),
                    const Color(0x99FFE45C),
                    _carga,
                  ),
                  border: Border.all(
                    color: Color.fromRGBO(255, 214, 64, 0.5 + 0.4 * latido),
                    width: 2,
                  ),
                ),
              ),
            ),
          ));
        }

        for (final o in _ovejas) {
          final quietaAdentro =
              o.estado == _Estado.corral &&
              o.enLaPuerta &&
              _dist(o.pos, _lugarAdentro(o.lugar)) < 0.01;
          final pose = quietaAdentro
              ? 1
              : 1 + ((_clock * 7 + o.pos.dx * 10).floor() % 3);
          final img = o.color.isEmpty ? 'oveja-$pose' : 'oveja-${o.color}';
          final salto = o.color.isEmpty || quietaAdentro
              ? 0.0
              : (math.sin(_clock * 14 + o.pos.dx * 9).abs() * 6);
          items.add((
            o.pos.dy,
            _at(
              o.pos - Offset(0, salto / _size.height),
              tamOveja,
              _flip(-o.cara, spr(img, alignment: Alignment.bottomCenter)),
              key: ObjectKey(o),
            ),
          ));
        }
        for (final p in _premios) {
          final fade = (1 - (p.edad - p.vida + 0.6) / 0.6).clamp(0.0, 1.0);
          items.add((
            p.pos.dy,
            _at(
              p.pos + Offset(0, math.sin(_clock * 5) * 0.01),
              w * 0.1,
              Opacity(
                opacity: fade,
                child: p.tipo == 'espiga'
                    ? spr('premio-espiga', dir: 'assets/juegos/honda')
                    : Image(
                        image: Recursos.instance.imagen(
                          'assets/juegos/objetos/lampara.png',
                        ),
                      ),
              ),
              key: ObjectKey(p),
            ),
          ));
        }
        items.add((
          _ovi.dy,
          _at(
            _ovi,
            w * 0.19,
            SideSheep(
              characterId: c,
              // Adentro del corral se queda quieta (sin moverse).
              t: quieta ? _quietaT : _clock,
              pose: _moviendo ? SidePose.run : SidePose.idle,
              faceRight: _cara >= 0,
            ),
            key: const ValueKey('ovi'),
          ),
        ));
        if (_corral) {
          // Lo de atrás del corral va antes que las ovejas que están adentro;
          // el frente las tapa.
          items.add((_enCorral(0, 0.3).dy, _corralImagen(frente: false)));
          items.add((_corralAbajo, _corralImagen(frente: true)));
        }
        items.sort((a, b) => a.$1.compareTo(b.$1));

        final juntadasTexto = _desafio ? '$_juntadas' : '$_juntadas/$_meta';
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _dedoAbajo,
          onPointerMove: _dedoMueve,
          onPointerUp: (e) => _dedoArriba(e.pointer),
          onPointerCancel: (e) => _dedoArriba(e.pointer),
          child: ClipRect(
            child: Stack(
              children: [
                Positioned.fill(child: FieldSky(t: _clock)),
                Positioned(
                  left: 0,
                  right: 0,
                  top: _size.height * 0.4,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF9CD86B), Color(0xFF6FBF4A)],
                      ),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.elliptical(w, 60),
                      ),
                      border: const Border(
                        top: BorderSide(color: Color(0xFF4E8A33), width: 3),
                      ),
                    ),
                  ),
                ),
                for (final it in items) it.$2,
                _Joystick(centro: _centroJoy, radio: _radioJoy, palanca: _joy),
                _BotonJuntar(
                  centro: _centroBoton,
                  radio: _radioBoton,
                  carga: _carga,
                  listo: _cerca != null,
                  apretado: _apretando,
                  latido: math.sin(_clock * 6),
                ),
                Positioned(
                  left: 8,
                  right: 8,
                  top: 8,
                  child: Row(
                    children: [
                      HudChip(
                        icon: spr('oveja-1'),
                        text: juntadasTexto,
                        width: 88,
                      ),
                      if (!_desafio) ...[
                        const SizedBox(width: 6),
                        HudChip(
                          icon: spr(
                            'premio-espiga',
                            dir: 'assets/juegos/honda',
                          ),
                          text: '$_espigas',
                        ),
                      ],
                      const Spacer(),
                      if (!_desafio) ...[
                        _Niveles(hechos: _nivel + (_cerrado ? 1 : 0)),
                        const SizedBox(width: 6),
                      ],
                      HudChip(
                        icon: const Icon(Icons.timer_rounded, size: 20),
                        text: _desafio
                            ? relojTexto(_timeLeft.ceilToDouble())
                            : '${_timeLeft.ceil()}',
                        width: _desafio ? 84 : 70,
                      ),
                    ],
                  ),
                ),
                if (_bannerT > 0 && _banner != null) GameBanner(_banner!),
              ],
            ),
          ),
        );
      },
    );
  }
}
