import 'dart:async';

import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../features/mascot/mascot_avatar.dart';
import '../comun/game_kit.dart';
import '../comun/marcador.dart';
import '../comun/side_sheep.dart';
import '../../core/resources/recursos.dart';
import '../../core/content/juegos_datos.dart';
import '../../core/sound/sonidos.dart';
import '../../core/sound/vibrar.dart';
import '../../core/interfaz/interfaz.dart';

part 'partes/dibujo.dart';
part 'partes/partida.dart';
part 'partes/piezas.dart';

/// La ovejita viajera: plataformas de costado al estilo clásico. Se mueve
/// con ← →, salta (doble salto) y rompe cántaros, canastas y cajas
/// saltando encima; a los zorros también se los marea saltándoles encima. Cada nivel combina un paisaje (selva,
/// desierto, aldea, río), un piso y un cielo (día, nublado, noche).
/// El juego va en un recuadro horizontal centrado; arriba el marcador y
/// abajo los controles, así nada se estira en pantallas altas.
class ViajeraGame extends StatefulWidget {
  const ViajeraGame({
    super.key,
    required this.ageLevel,
    required this.startLevel,
    required this.onRun,
    this.showIntro = true,
  });

  final int ageLevel;
  final int startLevel;
  final RunFinished onRun;
  final bool showIntro;

  @override
  State<ViajeraGame> createState() => _ViajeraGameState();
}

const _viaje = 'assets/juegos/viaje';

class _ViajeraGameState extends State<ViajeraGame>
    with SingleTickerProviderStateMixin {
  /// Para las partes que están en otros archivos
  /// (setState solo se puede llamar desde la propia clase).
  void _redibujar(VoidCallback cambio) => setState(cambio);

  late final Ticker _ticker = createTicker(_tick);
  final _rnd = math.Random();
  Size _box = Size.zero;
  Duration _last = Duration.zero;

  bool _intro = true, _over = false;
  double _clock = 0;
  int _hearts = 3, _espigas = 0, _talentos = 0;

  /// Nivel del tramo que se está jugando: al llegar a la carpa sigue el
  /// siguiente (más largo y más rápido) hasta completar los tramos de la
  /// partida (juegos.json → viajera.tramos) o quedarse sin corazones.
  late int _nivel = widget.startLevel;
  int _ganados = 0;
  String? _banner;
  double _bannerT = 0;

  double _px = 0.4, _py = _ground, _vy = 0, _face = 1;
  int _move = 0;
  bool _onGround = true;
  int _jumps = 0;
  double _hurt = 0;

  /// La pista «¡Salta encima!» va solo en la primera caja de la partida.
  _Thing? _primeraCaja;
  bool _pistaLista = false;
  double _safeX = 0.4;

  final List<_Plat> _plats = [];
  final List<_Thing> _things = [];
  late double _goalX;

  late final String _fondo, _base, _cielo;

  /// Proporción ancho/alto de cada imagen del escenario: se lee de la imagen
  /// misma, así un dibujo nuevo con otra forma encaja solo.
  final Map<String, double> _aspect = {};
  bool get _ready => _aspect.length == 3;

  // Datos del escenario (contenido/recursos/assets/juegos/juegos.json).
  Map<String, dynamic> get _piso => Map<String, dynamic>.from(
    JuegosDatos.mapa('viajera.pisos')[_base] as Map? ?? const {},
  );
  double get _baseTop => (_piso['arriba'] as num?)?.toDouble() ?? 0;
  Color get _soil => _hex(_piso['suelo'] as String?, const Color(0xFF4B3527));
  Color get _skyTop => _hex(
    JuegosDatos.mapa('viajera.cielos')[_cielo] as String?,
    const Color(0xFF52B2E4),
  );

  double get _diff => difficulty(widget.ageLevel, _nivel);

  /// Cada nivel más rápido y, dentro del camino, acelera a medida que se
  /// avanza (juegos.json → viajera.velocidad: base, por_dificultad,
  /// en_el_camino).
  double get _speed {
    final base = JuegosDatos.numero('viajera.velocidad.base', 0.62);
    final porDif = JuegosDatos.numero('viajera.velocidad.por_dificultad', 0.12);
    final camino = JuegosDatos.numero('viajera.velocidad.en_el_camino', 0.25);
    final avance = (_px / _goalX).clamp(0.0, 1.0);
    return (base + porDif * _diff) * (1 + camino * avance);
  }

  int get _tramos =>
      JuegosDatos.numero('viajera.tramos', 3).round().clamp(1, 10);

  @override
  void initState() {
    super.initState();
    final l = widget.startLevel - 1;
    final temas = JuegosDatos.lista('viajera.temas');
    _fondo = temas[l % temas.length];
    _base = switch (_fondo) {
      'desierto' => 'desierto',
      'aldea' => _rnd.nextBool() ? 'aldea' : 'desierto',
      'selva' => _rnd.nextBool() ? 'selva' : 'rio',
      _ => _rnd.nextBool() ? 'rio' : 'selva',
    };
    _cielo = const ['dia', 'nublado', 'noche'][(l + l ~/ 4) % 3];
    _loadSizes();
    _build();
    if (!widget.showIntro) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  // ---------- Dibujo ----------

  /// Qué tan adelante (en alturas del recuadro) se avisa un peligro.
  double get _avisoDistancia => JuegosDatos.numero('viajera.aviso', 1.6);

  @override
  Widget build(BuildContext context) {
    final c = AppScope.maybeOf(context)?.mascot?.characterId ?? 'ovejita';
    if (_intro) {
      return GameIntro(
        title: Interfaz.t(
          'viajera.viajera_game.de_viaje_con_abraham',
          'De viaje con Abraham',
        ),
        reference: Interfaz.t(
          'viajera.viajera_game.genesis_12_1_5',
          'Génesis 12:1-5',
        ),
        story: Interfaz.t(
          'viajera.viajera_game.dios_le_dijo_a_abraham_ve',
          'Dios le dijo a Abraham: «Ve a la tierra que yo te mostraré». Abraham confió y salió de viaje con su familia y sus rebaños. ¡Acompaña a tu ovejita hasta la carpa del pastor!',
        ),
        background: '$mundo/fondo-viajera.jpg',
        level: widget.startLevel,
        art: MascotAvatar(characterId: c, mood: MascotMood.greeting, size: 140),
        tips: [
          (
            Icons.swap_horiz_rounded,
            Interfaz.t(
              'viajera.viajera_game.muevete_con_las_flechas',
              'Muévete con las flechas ← →.',
            ),
          ),
          (
            Icons.arrow_upward_rounded,
            Interfaz.t(
              'viajera.viajera_game.salta_con_el_boton_verde_tocalo',
              'Salta con el botón verde; tócalo otra vez en el aire para un doble salto.',
            ),
          ),
          (
            Icons.inventory_2_rounded,
            Interfaz.t(
              'viajera.viajera_game.salta_encima_de_cajas_cantaros_y',
              'Salta encima de cajas, cántaros y canastas para romperlos.',
            ),
          ),
          (
            Icons.flag_rounded,
            Interfaz.t(
              'viajera.viajera_game.cuidado_con_los_pozos_y_llega',
              'Cuidado con los pozos y llega a la bandera.',
            ),
          ),
        ],
        onStart: _start,
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final boxH = math.min(w * 0.95, box.maxHeight * 0.64);
        _box = Size(w - 16, boxH);
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_skyTop, _skyTop, _soil],
              stops: const [0, 0.45, 0.55],
            ),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
                child: Row(
                  children: [
                    HeartsChip(_hearts),
                    const Spacer(),
                    HudChip(icon: spr('datiles'), text: '$_espigas'),
                    const SizedBox(width: 6),
                    HudChip(icon: spr('talento'), text: '$_talentos'),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: (_px / _goalX).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: const Color(0x88FFFFFF),
                    color: const Color(0xFF43A047),
                  ),
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: SizedBox(
                  width: w - 16,
                  height: boxH,
                  // Hasta saber la forma de cada imagen no se dibuja.
                  child: _ready ? _world(c) : const SizedBox.shrink(),
                ),
              ),
              const Spacer(),
              // Ovejitas que miran desde abajo, entre los controles.
              SizedBox(
                height: 54,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final (i, o) in const [
                      'oveja-crema',
                      'oveja-gris',
                    ].indexed)
                      Transform.translate(
                        offset: Offset(
                          0,
                          -math.sin(_clock * 3 + i * 2).abs() * 4,
                        ),
                        child: Transform.flip(
                          flipX: i == 1,
                          child: spr(o, h: 46),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                child: _controls(),
              ),
            ],
          ),
        );
      },
    );
  }
}
