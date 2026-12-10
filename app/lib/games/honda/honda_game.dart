import 'dart:async';

import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../features/mascot/mascot_avatar.dart';
import '../comun/game_common.dart';
import '../comun/game_kit.dart';
import '../comun/marcador.dart';
import '../comun/rig_puppet.dart';
import '../../core/resources/recursos.dart';
import '../../core/content/juegos_datos.dart';
import '../../core/sound/sonidos.dart';
import '../../core/sound/vibrar.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

part 'partes/dibujo.dart';
part 'partes/fisica.dart';
part 'partes/goliat.dart';
part 'partes/partida.dart';
part 'partes/piezas.dart';

const _dir = 'assets/juegos/honda';

/// La honda de David (1 Samuel 17), tipo Arkanoid.
///
/// La ovejita, de espaldas abajo, se mueve arrastrando el dedo y tira la
/// piedra con la honda al tocar. La piedra rebota, rompe la muralla y tiene
/// que alcanzar a Goliat, que camina arriba, salta, tira rocas y se cubre con
/// el escudo. Tres niveles por partida; 3 corazones.
class HondaGame extends StatefulWidget {
  const HondaGame({
    super.key,
    required this.level,
    required this.onFinish,
    this.showIntro = true,
    this.startLevel = 1,
    this.stoneTier = 0,
    this.onRun,
    this.lampara = false,
    this.semilla,
    this.onDesafio,
    this.datosDesafio = const {},
  });

  /// Desafío: los dos jugadores reciben las mismas murallas y el mismo
  /// Goliat.
  final int? semilla;

  /// Desafío: un minuto para sumar puntos (pedradas y Goliats vencidos);
  /// si una roca pega, se pierden puntos y la ovejita queda aturdida un
  /// momento, pero no se termina. Al acabar el tiempo se manda la marca.
  final DesafioTerminado? onDesafio;

  /// Puntos y tiempo del desafío (los manda el servidor): segundos, golpe,
  /// nivel y te_pega.
  final Map<String, dynamic> datosDesafio;

  /// El servidor sorteó una lamparita para esta partida: se esconde en una
  /// roca y, si la atrapa, se suma.
  final bool lampara;

  /// Nivel en el que empieza (minijuego con niveles sin fin).
  final int startLevel;

  /// Mejora de la piedra comprada con Talentos (0 a 4).
  final int stoneTier;

  /// Si está, se usa en lugar de [onFinish] (minijuego con niveles).
  final RunFinished? onRun;

  /// Muestra la historia y cómo se juega antes de empezar.
  final bool showIntro;

  /// 0: 3 a 6 años · 1: 7 a 11 · 2: jóvenes · 3: adultos.
  final int level;
  final GameFinished onFinish;

  @override
  State<HondaGame> createState() => _HondaGameState();
}

class _HondaGameState extends State<HondaGame>
    with SingleTickerProviderStateMixin {
  /// Para las partes de este juego que están en otros archivos
  /// (setState solo se puede llamar desde la propia clase).
  void _redibujar(VoidCallback cambio) => setState(cambio);

  late final Ticker _ticker = createTicker(_tick);
  final _rnd = math.Random();

  // Con semilla en un desafío: murallas y decisiones de Goliat iguales para
  // los dos (los efectos de polvo y escombros siguen al azar).
  late final _rndNivel = math.Random(widget.semilla);
  late final _rndGoliat = math.Random(
    widget.semilla == null ? null : widget.semilla! + 1,
  );

  // Desafío.
  bool get _desafio => widget.onDesafio != null;
  int _dato(String k, int defecto) =>
      (widget.datosDesafio[k] as num?)?.toInt() ?? defecto;
  late double _restante = _dato('segundos', 60).toDouble();
  int _puntos = 0, _tiradas = 0;

  /// Desafío: veces que le pegaste a Goliat y veces que te pegó una roca.
  int _pedradas = 0, _golpes = 0;
  double _aturdida = 0;
  RigLibrary? _lib;
  Size _size = Size.zero;
  Duration _last = Duration.zero;

  // Partida.
  bool _intro = true;
  late int _stage = widget.startLevel;
  int get _lastStage => widget.startLevel + 2;
  bool get _boss => _stage % 5 == 0;

  /// La piedra nivel N es la pensada para el nivel N del juego: los
  /// bloques y Goliat se ponen más duros con el nivel y la piedra más
  /// fuerte con el suyo (juegos.json → honda: dureza_por_nivel,
  /// fuerza_por_piedra).
  int get _piedraNivel => widget.stoneTier + 1;
  double get _damage =>
      1 +
      JuegosDatos.numero('honda.fuerza_por_piedra', 0.15) * (_piedraNivel - 1);
  double get _dureza =>
      1 + JuegosDatos.numero('honda.dureza_por_nivel', 0.15) * (_stage - 1);
  // Más grande hasta cierto punto (después solo más fuerte).
  double get _stoneK => 1 + 0.22 * math.min(widget.stoneTier, 4);
  int _hearts = 3;
  int _wins = 0;
  bool _lamparaPuesta = false;
  bool _lamparaAtrapada = false;
  int _espigas = 0;
  double _clock = 0;
  String? _banner;
  double _bannerT = 0;
  bool _over = false;

  // Ovejita.
  double _ovi = 0.5, _oviTarget = 0.5, _oviVel = 0, _walk = 0, _flash = 0;

  // Piedra.
  final List<Offset> _stones = [];
  double _cool = 0, _pull = 0;
  double _entry = 0; // animación de entrada (saluda, gira, saca la honda)
  bool _warned = false;
  static const _entryLen = 2.4;

  // Muralla y efectos.
  final List<_Brick> _bricks = [];
  final List<_Bit> _bits = [];
  final List<_Bit> _rocks = [];

  /// Pedazos de las rocas que se parten al tocar el piso.
  final List<_Bit> _pedazos = [];
  int _grupos = 0;

  /// Temblor de la pantalla: segundos que quedan, duración y fuerza (px).
  double _temblor = 0, _temblorLargo = 1, _temblorFuerza = 0;

  /// Ya dio el pisotón en este escudo.
  bool _piso = false;

  // Goliat.
  double _gx = 0.5, _gDir = 1, _gy = 0, _gVy = 0, _gStep = 0, _gRot = 0;
  double _gHp = 3;
  _GAction _g = _GAction.walk;
  double _gT = 0, _gNext = 3;
  String _gFace = 'goliat-cara-enojado';

  /// Parpadeo y «¡OH!» después de una pedrada (no se detiene).
  double _gBlink = 0;

  // Ritmo de Goliat (contenido/recursos/assets/juegos/juegos.json).
  double get _gSpeed => JuegosDatos.numero('honda.goliat.velocidad', 0.26);
  double get _gBlinkLen => JuegosDatos.numero('honda.goliat.parpadeo', 0.6);
  double get _rockSpeed =>
      JuegosDatos.numero('honda.goliat.roca_velocidad', 0.5) *
      (1 +
          JuegosDatos.numero('honda.goliat.roca_por_nivel', 0.1) *
              (_stage - 1));

  double get _speedK => difficulty(widget.level, _stage);

  @override
  void initState() {
    super.initState();
    final ready = RigLibrary.ready(_dir);
    if (ready != null) {
      _lib = ready;
      if (!widget.showIntro) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _start());
      }
      return;
    }
    RigLibrary.load(_dir).then((l) {
      if (!mounted) return;
      setState(() => _lib = l);
      if (!widget.showIntro) _start();
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  double get _w => _size.width;
  double get _h => _size.height;
  // Más cielo arriba: Goliat salta sin salirse de la pantalla.
  double get _platY => _h * 0.3;
  double get _gH => _h * 0.2;
  double get _oviH => _h * 0.22;

  /// Piso donde se para la ovejita (la misma plataforma de Goliat).
  double get _pisoH => _h * 0.035;
  double get _oviTop => _h - _pisoH - _oviH + _pisoH * 0.35;
  double get _slingY => _oviTop + _oviH * 0.27;
  Rect get _oviRect => Rect.fromLTWH(
    _ovi * _w - _oviH * 0.3,
    _oviTop + _oviH * 0.2,
    _oviH * 0.6,
    _oviH * 0.8,
  );

  /// Altura del piso donde caen las rocas y los bloques.
  double get _pisoY => _h - _pisoH;

  Rect get _goliatRect {
    final gw = _gH * 0.7;
    return Rect.fromLTWH(_gx * _w - gw / 2, _platY - _gH + _gy, gw, _gH);
  }

  /// Flecha mantenida: -1 izquierda, 1 derecha, 0 suelta.
  int _holdDir = 0;

  /// Dibujo de la lamparita (el mismo de los demás juegos).
  static const _lamparaImg = 'assets/juegos/objetos/lampara.png';

  @override
  Widget build(BuildContext context) {
    final lib = _lib;
    if (lib == null) return const Center(child: CircularProgressIndicator());
    if (_intro) return _introView();
    return Column(
      children: [
        // Marcador en una franja angosta: así queda más cielo para Goliat.
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
          child: Row(
            children: _desafio
                ? [
                    HudChip(
                      icon: _asset('assets/iconos/reloj.png'),
                      text: relojTexto(_restante),
                      width: 84,
                    ),
                    const Spacer(),
                    HudChip(
                      icon: _asset('assets/juegos/premios/estrella.png'),
                      text: '$_puntos',
                      width: 84,
                    ),
                    const SizedBox(width: 6),
                    // Las piedras desempatan: se ven mientras juegas.
                    HudChip(
                      icon: _img('ovi-piedra'),
                      text: '$_tiradas',
                      width: 78,
                    ),
                  ]
                : [
                    for (var i = 0; i < 3; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 2),
                        child: Opacity(
                          opacity: i < _hearts ? 1 : 0.25,
                          child: _img('premio-corazon', w: 26, h: 26),
                        ),
                      ),
                    const Spacer(),
                    HudChip(
                      icon: _img('premio-espiga'),
                      text: '$_espigas',
                      width: 78,
                    ),
                  ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final newSize = Size(box.maxWidth, box.maxHeight);
              if (_size != newSize) {
                final first = _size == Size.zero;
                _size = newSize;
                if (first) _buildLevel();
              }
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                // Tocar o arrastrar mueve a la ovejita hasta ese lugar.
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  // Cuando tiembla, todo el juego se sacude (un poquito
                  // agrandado para que no se vean los bordes).
                  child: Transform.translate(
                    offset: _sacudida,
                    child: Transform.scale(
                      scale: _temblor > 0 ? 1.04 : 1,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Image(
                              image: Recursos.instance.imagen(
                                '$_dir/fondo-valle-ela.jpg',
                              ),
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            left: _w * 0.06,
                            right: _w * 0.06,
                            top: _platY - 4,
                            height: _h * 0.035,
                            child: _img('plataforma', fit: BoxFit.fill),
                          ),
                          for (final b in _bricks)
                            Positioned.fromRect(
                              rect: b.rect,
                              child: Opacity(
                                // Suelto por el pisotón: titila antes de caer.
                                opacity:
                                    b.titila > 0 &&
                                        (b.titila * 16).floor().isEven
                                    ? 0.35
                                    : 1,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    _img(b.image, fit: BoxFit.fill),
                                    if (b.heart || b.lampara)
                                      Padding(
                                        padding: EdgeInsets.all(
                                          b.rect.height * 0.1,
                                        ),
                                        child: b.lampara
                                            ? _asset(_lamparaImg)
                                            : _img('premio-corazon'),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          _goliat(lib),
                          if (_gBlink > 0)
                            Positioned(
                              left: _goliatRect.right - _gH * 0.05,
                              top: _goliatRect.top - _gH * 0.12,
                              child: Globito(
                                Interfaz.t('honda.honda_game.oh', '¡OH!'),
                                tamano: _gH * 0.13,
                                latido: _gBlink / _gBlinkLen,
                              ),
                            ),
                          for (final b in [..._bits, ..._rocks, ..._pedazos])
                            Positioned(
                              left: b.pos.dx - b.size / 2,
                              top: b.pos.dy - b.size / 2,
                              width: b.size,
                              height: b.size,
                              child: Opacity(
                                opacity: b.prize != null
                                    ? 1
                                    : (1 - b.age / b.life).clamp(0.0, 1.0),
                                child: Transform.rotate(
                                  angle: b.angle,
                                  child: b.prize == 'lampara'
                                      ? _asset(b.img)
                                      : _img(b.img),
                                ),
                              ),
                            ),
                          // Piso de la ovejita, de lado a lado.
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: _pisoH,
                            child: _img('plataforma', fit: BoxFit.fill),
                          ),
                          _oviBack(lib),
                          for (final st in _stones)
                            Positioned(
                              left: st.dx - _w * 0.03 * _stoneK,
                              top: st.dy - _w * 0.03 * _stoneK,
                              width: _w * 0.06 * _stoneK,
                              height: _w * 0.06 * _stoneK,
                              child: Transform.rotate(
                                angle: -math.pi / 2,
                                child: _img('ovi-piedra-movimiento'),
                              ),
                            ),
                          if (_bannerT > 0 && _banner != null)
                            Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xEEFFFBF0),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFF5D4037),
                                    width: 3,
                                  ),
                                ),
                                child: Text(
                                  _banner!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF3E2723),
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
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Row(
            children: [
              HoldButton(
                icon: Icons.arrow_back_rounded,
                size: 74,
                onDown: () => _hold(-1),
                onUp: () {
                  if (_holdDir == -1) _hold(0);
                },
              ),
              const SizedBox(width: 12),
              HoldButton(
                icon: Icons.arrow_forward_rounded,
                size: 74,
                onDown: () => _hold(1),
                onUp: () {
                  if (_holdDir == 1) _hold(0);
                },
              ),
              const Spacer(),
              Listener(
                onPointerDown: (_) => _shoot(),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 120),
                  opacity: _stones.isEmpty ? 1 : 0.5,
                  child: Container(
                    width: 92,
                    height: 92,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFF9A825),
                      border: Border.all(color: Colors.white, width: 4),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x55000000),
                          blurRadius: 6,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: _img('ovi-piedra'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
