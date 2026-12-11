import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../features/mascot/mascot_avatar.dart';
import '../comun/game_kit.dart';
import '../comun/marcador.dart';
import '../../core/resources/recursos.dart';
import '../../core/content/juegos_datos.dart';
import '../../core/content/personajes.dart';
import '../../core/sound/vibrar.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/ui/app_background.dart';

/// Arma la figura: un rompecabezas en movimiento. Las piezas pasan por una
/// cinta y hay que tocar justo cuando la correcta queda sobre el molde.
/// Personajes: 3 partes de arriba abajo (cabeza, cuerpo, pies); la primera
/// cabeza la elige el jugador y define a quién hay que armar. Animales
/// (desde el nivel 2): 4 partes de izquierda a derecha. Empieza lento y
/// cada figura completada acelera la cinta.
class FiguraGame extends StatefulWidget {
  const FiguraGame({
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
  State<FiguraGame> createState() => _FiguraGameState();
}

const _dir = 'assets/juegos/figura';

/// Figura: imagen recortada y su proporción ancho/alto.
class _Fig {
  const _Fig(this.path, this.aspect);
  final String path;
  final double aspect;
}

class _FiguraGameState extends State<FiguraGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _rnd = math.Random();
  Duration _last = Duration.zero;
  Size _size = Size.zero;

  bool _intro = true, _over = false;
  int _hearts = 3, _espigas = 0, _talentos = 0, _done = 0;
  String? _banner;
  double _bannerT = 0;

  // Figura en curso.
  late bool _animal; // animales: columnas; personas: filas
  int get _parts => _animal ? 4 : 3;
  _Fig? _target; // null hasta elegir la primera pieza
  int _part = 0;
  final List<_Fig?> _placed = [];
  List<_Fig> _belt = [];
  double _beltX = 0;
  double _flashBad = 0, _flashGood = 0;

  static const _rounds = 3;

  double get _diff => difficulty(widget.ageLevel, widget.startLevel);
  double get _speed => (0.32 + 0.08 * _done) * _diff; // anchos de pieza / s

  @override
  void initState() {
    super.initState();
    _newFigure();
    if (!widget.showIntro) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  _Fig _fig(String name) => _animal
      ? _Fig('$_dir/a-$name.webp', 1.45)
      : _Fig('$_dir/p-$name.webp', 0.62);

  void _newFigure() {
    _animal = widget.startLevel >= 2 && _done == 1;
    _target = null;
    _part = 0;
    _placed
      ..clear()
      ..addAll(List.filled(_parts, null));
    _fillBelt();
  }

  /// Cinta de la parte actual: la correcta (si ya hay figura) y otras.
  void _fillBelt() {
    // Personajes del álbum que tienen figura, o animales del archivo de
    // juegos (todo del servidor).
    final pool = _animal
        ? [...JuegosDatos.lista('figura.animales')]
        : [
            for (final p in personajes)
              if (Recursos.instance.existe('$_dir/p-${p.id}.webp')) p.id,
          ];
    pool.shuffle(_rnd);
    final n = 5 + math.min(3, widget.startLevel ~/ 2).toInt();
    final picks = pool.take(n).map(_fig).toList();
    final t = _target;
    if (t != null && !picks.any((f) => f.path == t.path)) {
      picks[_rnd.nextInt(picks.length)] = t;
    }
    _belt = picks;
    _beltX = _rnd.nextDouble() * picks.length;
  }

  void _start() {
    setState(() {
      _intro = false;
      _banner = Interfaz.f('figura.figura_game.nivel', 'Nivel {1}', [
        widget.startLevel,
      ]);
      _bannerT = 1.2;
    });
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = math.min(0.033, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_over || dt <= 0) return;
    _bannerT = math.max(0, _bannerT - dt);
    _flashBad = math.max(0, _flashBad - dt);
    _flashGood = math.max(0, _flashGood - dt);
    if (_part < _parts) {
      _beltX = (_beltX + _speed * dt) % _belt.length;
    }
    setState(() {});
  }

  /// Índice de la pieza más cercana al molde.
  int get _centerIndex {
    final n = _belt.length;
    return ((-_beltX).round() % n + n) % n;
  }

  void _press() {
    if (_over || _intro || _part >= _parts || _flashGood > 0.3) return;
    final f = _belt[_centerIndex];
    if (_target == null) {
      // La primera pieza elige la figura.
      _target = f;
      _placeGood(f);
      return;
    }
    if (f.path == _target!.path) {
      _placeGood(f);
    } else {
      _flashBad = 0.6;
      Vibrar.suave();
      _hearts--;
      _banner = Interfaz.t('figura.figura_game.esa_no_es', '¡Esa no es!');
      _bannerT = 0.8;
      if (_hearts <= 0) _end();
    }
  }

  void _placeGood(_Fig f) {
    _placed[_part] = f;
    _part++;
    _espigas++;
    Marcador.instancia.sumar('pieza');
    _flashGood = 0.5;
    if (_part >= _parts) {
      _done++;
      _talentos++;
      Marcador.instancia.sumar('figura');
      _banner = Interfaz.t(
        'figura.figura_game.figura_completa',
        '¡Figura completa!',
      );
      _bannerT = 1.2;
      Future.delayed(const Duration(milliseconds: 1300), () {
        if (!mounted || _over) return;
        if (_done >= _rounds) return _end();
        setState(_newFigure);
      });
    } else {
      _fillBelt();
    }
  }

  void _end() {
    if (_over) return;
    _over = true;
    _ticker.stop();
    final won = _done >= _rounds;
    _banner = won
        ? Interfaz.t('figura.figura_game.armaste_todas', '¡Armaste todas!')
        : Interfaz.t('figura.figura_game.casi', '¡Casi!');
    _bannerT = 3;
    setState(() {});
    final stars = won ? (_hearts == 3 ? 3 : 2) : (_done > 0 ? 1 : 0);
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) {
        widget.onRun(
          stars,
          level: won ? widget.startLevel + 1 : widget.startLevel,
          espigas: _espigas,
          talentos: _talentos,
        );
      }
    });
  }

  // ---------- Dibujo ----------

  /// Muestra solo la parte [i] de la figura (fila o columna).
  Widget _piece(_Fig f, int i, double w, double h) {
    final pw = _animal ? w / _parts : w;
    final ph = _animal ? h : h / _parts;
    return SizedBox(
      width: pw,
      height: ph,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: w,
          maxWidth: w,
          minHeight: h,
          maxHeight: h,
          child: Transform.translate(
            offset: _animal ? Offset(-i * pw, 0) : Offset(0, -i * ph),
            child: Image(
              image: Recursos.instance.imagen(f.path),
              width: w,
              height: h,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
          ),
        ),
      ),
    );
  }

  Widget _board(double bw, double bh) {
    // Molde de proporción fija: las figuras se ven enteras, sin deformar.
    final aspect = _animal ? 1.45 : 0.62;
    // Tamaño del molde: grande pero dejando lugar a la cinta.
    var fw = bw * (_animal ? 0.86 : 0.5);
    var fh = fw / aspect;
    if (fh > bh * 0.8) {
      fh = bh * 0.8;
      fw = fh * aspect;
    }
    final left = (bw - fw) / 2, top = (bh - fh) / 2;
    final pw = _animal ? fw / _parts : fw;
    final ph = _animal ? fh : fh / _parts;

    Offset slot(int i) =>
        _animal ? Offset(left + i * pw, top) : Offset(left, top + i * ph);

    final children = <Widget>[
      // Molde: silueta de la figura elegida o marco vacío.
      Positioned(
        left: left - 6,
        top: top - 6,
        width: fw + 12,
        height: fh + 12,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0x66FFFFFF),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF8D6E63), width: 3),
          ),
        ),
      ),
      if (_target != null)
        Positioned(
          left: left,
          top: top,
          width: fw,
          height: fh,
          child: ColorFiltered(
            colorFilter: const ColorFilter.mode(
              Color(0x55000000),
              BlendMode.srcIn,
            ),
            child: Image(
              image: Recursos.instance.imagen(_target!.path),
              fit: BoxFit.contain,
            ),
          ),
        ),
      // Divisiones del molde.
      for (var i = 1; i < _parts; i++)
        Positioned(
          left: _animal ? left + i * pw - 1 : left,
          top: _animal ? top : top + i * ph - 1,
          width: _animal ? 2 : fw,
          height: _animal ? fh : 2,
          child: const ColoredBox(color: Color(0x88FFFFFF)),
        ),
      // Piezas ya puestas.
      for (var i = 0; i < _parts; i++)
        if (_placed[i] != null)
          Positioned(
            left: slot(i).dx,
            top: slot(i).dy,
            child: _piece(_placed[i]!, i, fw, fh),
          ),
    ];

    if (_part < _parts) {
      final s = slot(_part);
      final gap = pw * 1.25;
      final cx = s.dx; // la pieza centrada cae justo en el hueco
      // Franja de la cinta.
      children.add(
        Positioned(
          left: 0,
          right: 0,
          top: s.dy - 8,
          height: ph + 16,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0x55FFF3D6),
              border: Border.symmetric(
                horizontal: BorderSide(
                  color: Color.lerp(
                    const Color(0xFF8D6E63),
                    const Color(0xFFE53935),
                    (_flashBad / 0.6).clamp(0.0, 1.0),
                  )!,
                  width: 4,
                ),
              ),
            ),
          ),
        ),
      );
      final n = _belt.length;
      for (var k = 0; k < n; k++) {
        var x = cx + (k + _beltX) * gap;
        final span = n * gap;
        x = ((x - cx + span / 2) % span + span) % span - span / 2 + cx;
        if (x < -pw || x > bw + pw) continue;
        final centered = k == _centerIndex;
        children.add(
          Positioned(
            left: x,
            top: s.dy,
            child: Opacity(
              opacity: centered ? 1 : 0.85,
              child: _piece(_belt[k], _part, fw, fh),
            ),
          ),
        );
      }
      // Marco del hueco.
      children.add(
        Positioned(
          left: s.dx - 4,
          top: s.dy - 4,
          width: pw + 8,
          height: ph + 8,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _flashBad > 0
                      ? const Color(0xFFE53935)
                      : const Color(0xFFFFD54F),
                  width: 4,
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (_flashGood > 0) {
      children.add(
        Positioned(
          left: left - 10,
          top: top - 10,
          width: fw + 20,
          height: fh + 20,
          child: IgnorePointer(
            child: Opacity(
              opacity: (_flashGood / 0.5).clamp(0.0, 1.0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFF66BB6A), width: 6),
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (_bannerT > 0 && _banner != null) children.add(GameBanner(_banner!));
    return Stack(clipBehavior: Clip.hardEdge, children: children);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.maybeOf(context)?.mascot?.characterId ?? 'ovejita';
    if (_intro) {
      return GameIntro(
        title: Interfaz.t(
          'figura.figura_game.arma_la_figura',
          'Arma la figura',
        ),
        reference: Interfaz.t(
          'figura.figura_game.salmo_139_13_14',
          'Salmo 139:13-14',
        ),
        story: Interfaz.t(
          'figura.figura_game.dios_nos_formo_a_cada_uno',
          'Dios nos formó a cada uno con amor, parte por parte: «Te alabo porque soy una creación admirable». ¡Arma a los personajes de la Biblia y a los animales!',
        ),
        level: widget.startLevel,
        art: MascotAvatar(characterId: c, mood: MascotMood.happy, size: 140),
        tips: [
          (
            Icons.touch_app_rounded,
            Interfaz.t(
              'figura.figura_game.las_piezas_pasan_por_la_cinta',
              'Las piezas pasan por la cinta: toca cuando la correcta esté en el marco amarillo.',
            ),
          ),
          (
            Icons.face_rounded,
            Interfaz.t(
              'figura.figura_game.la_primera_cabeza_que_elijas_decide',
              'La primera cabeza que elijas decide a quién vas a armar.',
            ),
          ),
          (
            Icons.heart_broken_rounded,
            Interfaz.t(
              'figura.figura_game.si_pones_una_pieza_equivocada_pierdes',
              'Si pones una pieza equivocada pierdes un corazón.',
            ),
          ),
          (
            Icons.speed_rounded,
            Interfaz.t(
              'figura.figura_game.cada_figura_completa_hace_la_cinta',
              'Cada figura completa hace la cinta más rápida.',
            ),
          ),
        ],
        onStart: _start,
      );
    }
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF4DC), Color(0xFFDCEFC8)],
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
            child: Row(
              children: [
                HeartsChip(_hearts),
                const Spacer(),
                HudChip(
                  icon: const Icon(Icons.extension_rounded, size: 20),
                  text: '$_done/$_rounds',
                  width: 76,
                ),
                const SizedBox(width: 6),
                HudChip(icon: spr('datiles'), text: '$_espigas'),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Text(
              _target == null
                  ? (_animal
                        ? Interfaz.t(
                            'figura.figura_game.elige_la_primera_parte',
                            'Elige la primera parte',
                          )
                        : Interfaz.t(
                            'figura.figura_game.elige_una_cabeza',
                            'Elige una cabeza',
                          ))
                  : Interfaz.t(
                      'figura.figura_game.busca_la_parte_que_sigue',
                      '¡Busca la parte que sigue!',
                    ),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: Color(0xFF3E2723),
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                _size = Size(box.maxWidth, box.maxHeight);
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (_) => _press(),
                  child: _board(_size.width, _size.height),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: Listener(
              onPointerDown: (_) => _press(),
              child: Container(
                height: 76,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF43A047),
                  borderRadius: BorderRadius.circular(38),
                  border: Border.all(color: Colors.white, width: 4),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x55000000),
                      blurRadius: 6,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  Interfaz.t('figura.figura_game.ahi', '¡AHÍ!'),
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    shadows: Halo.sin,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
