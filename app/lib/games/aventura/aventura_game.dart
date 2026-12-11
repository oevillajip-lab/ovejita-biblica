import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/content/juegos_datos.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/resources/recursos.dart';
import '../../core/sound/sonidos.dart';
import '../../core/sound/vibrar.dart';
import '../../core/ui/astros.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/numeros.dart';
import '../../features/mascot/mascot_avatar.dart';
import '../comun/game_kit.dart';
import '../comun/juntables.dart';
import '../comun/marcador.dart';
import '../comun/side_sheep.dart';

part 'partes/armado.dart';
part 'partes/datos.dart';
part 'partes/dibujo.dart';
part 'partes/fisica.dart';
part 'partes/hud.dart';
part 'partes/pintores.dart';

/// La gran aventura (plataformas en 2D, como Mario): la ovejita recorre la
/// Biblia de Génesis a Apocalipsis, un mundo por nivel. Dos capas (el fondo
/// del mundo y el suelo de frente), el sol o la luna que la acompañan, y
/// cosas animadas sin dibujos nuevos (gelatina, giran, laten, flotan). Los
/// animales son buenos: saltar encima impulsa. Todo sale del contenido
/// (juegos.json → aventura) y cada nivel es siempre igual (para el ranking).
class AventuraGame extends StatefulWidget {
  const AventuraGame({
    super.key,
    required this.ageLevel,
    required this.startLevel,
    required this.onRun,
    this.showIntro = true,
  });

  /// 0: 3 a 6 años · 1: 7 a 11 · 2: jóvenes · 3: adultos.
  final int ageLevel;

  /// Nivel del jugador: el mundo que toca (pasados los 20, vuelve a
  /// empezar más difícil).
  final int startLevel;
  final RunFinished onRun;
  final bool showIntro;

  /// Está encendida en el servidor y trae sus mundos. Si no, se juega la
  /// viajera de antes (nunca una pantalla rota).
  static bool get disponible {
    final m = JuegosDatos.mapa('aventura');
    final niveles = m['niveles'];
    return m['activa'] != false && niveles is List && niveles.isNotEmpty;
  }

  @override
  State<AventuraGame> createState() => _AventuraGameState();
}

class _AventuraGameState extends State<AventuraGame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _datos = _Datos();
  late final int _indice = (widget.startLevel - 1) % _datos.niveles.length;
  late final int _vuelta = (widget.startLevel - 1) ~/ _datos.niveles.length;
  _Nivel get _nivel => _datos.niveles[_indice];

  // El camino.
  final List<_Tramo> _tramos = [];
  final List<_Plat> _plats = [];
  final List<_Cosa> _cosas = [];
  final List<(double, double)> _agua = [];
  double _banderaX = 1e9, _metaX = 30;
  double? _aspectoFondo, _aspectoFranja;

  // La ovejita.
  double _px = 0.4, _py = 0.8, _vy = 0, _mira = 1, _seguro = 0.4;
  int _mover = 0;
  bool _enPiso = true;

  /// La plataforma donde está parada (si se mueve, la lleva).
  _Plat? _sobre;
  double _coyote = 0, _pideSalto = 0, _herida = 0, _estrella = 0;
  late final int _maxCorazones = _datos.f('corazones', 3).round().clamp(1, 9);
  late int _corazones = _maxCorazones;
  int _espigas = 0, _talentos = 0;
  bool _pasoBandera = false;

  // Partida.
  late bool _intro = widget.showIntro;
  bool _fin = false;
  double _reloj = 0;
  Size _caja = Size.zero;
  Duration _ultimo = Duration.zero;
  String? _avisoTexto;
  double _avisoT = 0;

  /// setState desde las partes (extensiones).
  void _redibujar(VoidCallback f) {
    if (mounted) setState(f);
  }

  void _aviso(String texto) {
    _avisoTexto = texto;
    _avisoT = 1.6;
  }

  @override
  void initState() {
    super.initState();
    _armar();
    unawaited(_leerFondo());
    if (!_intro) _empezar();
  }

  Future<void> _leerFondo() async {
    if (_nivel.fondo.isNotEmpty) {
      final t = await Recursos.instance.tamano(_nivel.fondo);
      if (t.height > 0) _redibujar(() => _aspectoFondo = t.width / t.height);
    }
    if (_nivel.franja case final f?) {
      final t = await Recursos.instance.tamano(f);
      if (t.height > 0) _redibujar(() => _aspectoFranja = t.width / t.height);
    }
  }

  void _empezar() {
    _intro = false;
    _aviso(_nivel.titulo);
    _avisoT = 2;
    _ticker.start();
  }

  void _terminar(bool gano) {
    if (_fin) return;
    _fin = true;
    _mover = 0;
    _ticker.stop();
    if (gano) {
      Marcador.instancia.sumar('meta');
      unawaited(Sonidos.instance.tocar('ganar'));
    }
    _aviso(
      gano
          ? Interfaz.t('aventura.llegaste', '¡Llegaste!')
          : Interfaz.t('aventura.casi', '¡Casi! Inténtalo otra vez'),
    );
    _avisoT = 3;
    _redibujar(() {});
    final estrellas = gano
        ? (_corazones == _maxCorazones ? 3 : 2)
        : (_pasoBandera ? 1 : 0);
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      widget.onRun(
        estrellas,
        level: gano ? widget.startLevel + 1 : widget.startLevel,
        espigas: _espigas,
        talentos: _talentos,
      );
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final personaje =
        AppScope.maybeOf(context)?.mascot?.characterId ?? 'ovejita';
    if (_intro) {
      return GameIntro(
        title: _nivel.titulo,
        reference: _nivel.referencia,
        story: _nivel.historia,
        background: _nivel.fondo.isNotEmpty
            ? _nivel.fondo
            : '$mundo/fondo-viajera.jpg',
        level: widget.startLevel,
        art: MascotAvatar(
          characterId: personaje,
          mood: MascotMood.greeting,
          size: 140,
        ),
        tips: [
          (
            Icons.swap_horiz_rounded,
            Interfaz.t('aventura.flechas', 'Muévete con las flechas ← →.'),
          ),
          (
            Icons.arrow_upward_rounded,
            Interfaz.t(
              'aventura.saltar',
              'Salta con el botón verde: mantenlo para saltar más alto.',
            ),
          ),
          (
            Icons.pets_rounded,
            Interfaz.t(
              'aventura.animales',
              'Los animales son tus amigos: salta encima y te impulsan.',
            ),
          ),
          (
            Icons.local_fire_department_rounded,
            Interfaz.t(
              'aventura.peligros',
              'Esquiva el fuego, las espinas y los pozos. ¡Llega a la meta!',
            ),
          ),
        ],
        onStart: () => setState(_empezar),
      );
    }
    // Pantalla completa (se juega acostado): los botones van encima.
    return Stack(
      children: [
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, box) {
              _caja = box.biggest;
              return ClipRect(child: _mundo(personaje));
            },
          ),
        ),
        _controles(),
      ],
    );
  }
}
