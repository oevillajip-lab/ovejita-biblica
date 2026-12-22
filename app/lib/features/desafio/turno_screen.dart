import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/push/push_service.dart';
import '../../core/sound/sonidos.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/scene_text.dart';
import '../mascot/mascot_avatar.dart';
import '../roulette/roulette_category.dart';
import '../roulette/roulette_wheel.dart';
import '../../core/ui/diseno.dart';
import 'desafio_repository.dart';
import 'resultado_screen.dart';
import 'widgets/tarjetas_ruleta.dart';
import '../../core/sound/vibrar.dart';
import '../../core/errores/errores.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

part 'widgets/turno_ruleta.dart';

/// Mi turno de un desafío: preguntas de a una con reloj, hasta el primer
/// error. Salir (atrás o dejar la app) es abandonar: se pierde la partida.
/// En ¡A girar! cada pregunta sale de girar la ruleta, acertar da la tarjeta
/// de su categoría y fallar le pasa el turno al otro (salir no es perder: la
/// pregunta abierta cuenta como fallada).
class TurnoScreen extends StatefulWidget {
  const TurnoScreen({
    super.key,
    required this.desafioId,
    required this.juego,
    required this.otroNombre,
  });

  final int desafioId;
  final JuegoDesafio juego;
  final String otroNombre;

  @override
  State<TurnoScreen> createState() => _TurnoScreenState();
}

class _TurnoScreenState extends State<TurnoScreen>
    with SingleTickerProviderStateMixin {
  DesafioRepository? _repo;

  // ¡A girar!: la ruleta antes de cada pregunta y las tarjetas de los dos.
  bool get _esRuleta => widget.juego.ruleta;
  late final AnimationController _giro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  Animation<double>? _giroAnim;
  final _azar = math.Random();
  double _angulo = 0;
  bool _enRuleta = false;
  bool _girando = false;
  RouletteCategory? _cayo;
  Set<String> _mias = const {};
  Set<String> _suyas = const {};
  PreguntaDesafio? _q;
  RespuestaDesafio? _r;
  int? _elegida;
  bool _enviando = false;
  bool _terminado = false;
  bool _sinConexion = false;
  Timer? _reloj;
  double _restante = 0;
  AppLifecycleListener? _vida;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_repo == null) {
      _repo = DesafioRepository(AppScope.of(context).client);
      if (_esRuleta) {
        // Ruleta: dejar la app no es perder (la pregunta abierta vence sola
        // y cuenta como fallada).
        _giro.addListener(() {
          if (mounted) setState(() => _angulo = _giroAnim?.value ?? _angulo);
        });
        unawaited(_cargarTarjetas());
      } else {
        // Dejar la app en medio del turno es abandonar.
        _vida = AppLifecycleListener(onPause: () => unawaited(_abandonar()));
      }
      unawaited(_siguiente());
    }
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _vida?.dispose();
    _giro.dispose();
    super.dispose();
  }

  /// Ruleta: las tarjetas de los dos al entrar.
  Future<void> _cargarTarjetas() async {
    try {
      final d = await _repo!.ver(widget.desafioId);
      if (!mounted || d == null) return;
      setState(() {
        _mias = d.misTarjetas ?? const {};
        _suyas = d.susTarjetas ?? const {};
      });
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'turno_screen.tarjetas');
    }
  }

  /// Ruleta: «¡Girar!». El servidor elige la categoría y la pregunta; la
  /// ruleta da sus vueltas y cae ahí, y recién entonces aparece la pregunta.
  Future<void> _girar() async {
    if (_girando) return;
    setState(() {
      _girando = true;
      _cayo = null;
      _sinConexion = false;
    });
    PreguntaDesafio? q;
    try {
      q = await _repo!.pregunta(widget.desafioId);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'turno_screen.girar');
      if (mounted) {
        setState(() {
          _girando = false;
          _sinConexion = true;
        });
      }
      return;
    }
    if (!mounted) return;
    if (q == null) {
      // Ya no me toca (terminó): al resultado.
      final d = await _repo!.ver(widget.desafioId);
      if (mounted && d != null) _irAlResultado(d);
      return;
    }
    final actual = q;
    _giroAnim = Tween(
      begin: _angulo,
      end: anguloPara(actual.categoria, _angulo, _azar),
    ).animate(CurvedAnimation(parent: _giro, curve: Curves.easeOutCubic));
    unawaited(Sonidos.instance.tocar('lanzar'));
    await _giro.forward(from: 0);
    if (!mounted) return;
    setState(() {
      _cayo = RouletteCategory.all
          .where((c) => c.id == actual.categoria)
          .firstOrNull;
      _mias = actual.tarjetas;
      _suyas = actual.tarjetasRival;
    });
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    setState(() {
      _girando = false;
      _enRuleta = false;
    });
    _mostrar(actual);
  }

  /// Muestra la pregunta y larga su reloj (en la ruleta, sin contar el giro).
  void _mostrar(PreguntaDesafio actual) {
    setState(() {
      _q = actual;
      _restante = _esRuleta
          ? math.min(actual.restante, actual.segundos.toDouble())
          : actual.restante;
    });
    _reloj?.cancel();
    _reloj = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _r != null || _enviando) return;
      setState(() => _restante -= 0.1);
      if (_restante <= 0) unawaited(_responder(-1));
    });
  }

  Future<void> _siguiente() async {
    if (_esRuleta) {
      // Ruleta: antes de cada pregunta, a girar.
      setState(() {
        _q = null;
        _r = null;
        _elegida = null;
        _enRuleta = true;
      });
      return;
    }
    setState(() {
      _q = null;
      _r = null;
      _elegida = null;
      _sinConexion = false;
    });
    PreguntaDesafio? q;
    try {
      q = await _repo!.pregunta(widget.desafioId);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'turno_screen.siguiente');
      if (mounted) setState(() => _sinConexion = true);
      return;
    }
    if (!mounted) return;
    if (q == null) {
      // Ya no me toca (terminó el turno): al resultado.
      final d = await _repo!.ver(widget.desafioId);
      if (mounted && d != null) _irAlResultado(d);
      return;
    }
    _mostrar(q);
  }

  Future<void> _responder(int opcion) async {
    final q = _q;
    if (q == null || _r != null || _enviando) return;
    _reloj?.cancel();
    setState(() {
      _elegida = opcion;
      _enviando = true;
    });
    RespuestaDesafio? r;
    try {
      r = await _repo!.responder(widget.desafioId, q.idx, opcion);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'turno_screen.responder');
      if (mounted) {
        setState(() {
          _enviando = false;
          _sinConexion = true;
        });
      }
      return;
    }
    if (!mounted) return;
    if (r == null) {
      await _siguiente();
      return;
    }
    unawaited(Sonidos.instance.tocar(r.correcta ? 'acierto' : 'error'));
    if (!r.correcta) Vibrar.suave();
    setState(() {
      _r = r;
      _enviando = false;
      if (_esRuleta) _mias = r!.tarjetas;
    });
    await Future<void>.delayed(Duration(milliseconds: r.correcta ? 900 : 1800));
    if (!mounted) return;
    final fin = r.desafio;
    if (r.fin && fin != null) {
      _avisar();
      _irAlResultado(fin);
    } else {
      await _siguiente();
    }
  }

  Future<void> _abandonar() async {
    if (_terminado) return;
    _terminado = true;
    _reloj?.cancel();
    Desafio? d;
    try {
      d = await _repo!.abandonar(widget.desafioId);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'turno_screen.abandonar');
      // Sin conexión: el servidor igual cierra el turno cuando pasa el
      // tiempo de la pregunta.
    }
    if (d != null) _avisar();
    if (mounted && d != null) _irAlResultado(d);
  }

  /// Le avisa al otro jugador: le toca, terminó o abandoné.
  void _avisar() => unawaited(
    PushService.notify('desafio', {'desafio_id': widget.desafioId}),
  );

  /// Atrás: avisa que salir es perder (en la ruleta, que la pregunta abierta
  /// cuenta como fallada y le toca al otro).
  Future<void> _quiereSalir() async {
    if (_esRuleta) {
      final q = _q;
      if (q == null || _r != null) {
        if (!_girando && mounted) {
          _terminado = true;
          Navigator.of(context).pop();
        }
        return;
      }
      final salir = await showGameDialog(
        context,
        title: Interfaz.t('desafio.turno_screen.salir_del_turno', '¿Salir?'),
        message: Interfaz.f(
          'desafio.turno_screen.esta_pregunta_cuenta_como_fallada',
          'Esta pregunta cuenta como fallada y le toca a {1}.',
          [widget.otroNombre],
        ),
        confirmLabel: Interfaz.t('desafio.turno_screen.salir', 'Salir'),
        cancelLabel: Interfaz.t(
          'desafio.turno_screen.seguir_jugando_2',
          'Seguir jugando',
        ),
      );
      if (salir && mounted) await _responder(-1);
      return;
    }
    final salir = await showGameDialog(
      context,
      title: Interfaz.t(
        'desafio.turno_screen.abandonar_el_desafio',
        '¿Abandonar el desafío?',
      ),
      message:
          '${Interfaz.t('desafio.turno_screen.si_sales_ahora_pierdes_la_pa', 'Si sales ahora pierdes la partida, aunque lleves aciertos, y gana ')}'
          '${widget.otroNombre}.',
      confirmLabel: Interfaz.t(
        'desafio.turno_screen.salir_y_perder',
        'Salir y perder',
      ),
      cancelLabel: Interfaz.t(
        'desafio.turno_screen.seguir_jugando',
        'Seguir jugando',
      ),
      confirmColor: PlayfulColors.red,
    );
    if (salir && mounted) await _abandonar();
  }

  void _irAlResultado(Desafio d) {
    _terminado = true;
    _reloj?.cancel();
    unawaited(
      Navigator.of(context).pushReplacement(
        RutaServidor<void>(builder: (_) => ResultadoScreen(desafio: d)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _q;
    final idCategoria = q?.categoria;
    final categoria = RouletteCategory.all
        .where((c) => c.id == idCategoria)
        .firstOrNull;
    return PopScope(
      canPop: _terminado,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_quiereSalir());
      },
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.f(
                    'desafio.turno_screen.desafio',
                    'Desafío · {1}',
                    [widget.juego.nombre],
                  ),
                  showHome: false,
                ),
                Expanded(
                  child: _sinConexion
                      ? _SinConexion(
                          onReintentar: _esRuleta ? _girar : _siguiente,
                        )
                      : _esRuleta && _enRuleta
                      ? _Ruleta(
                          angulo: _angulo,
                          mias: _mias,
                          suyas: _suyas,
                          otroNombre: widget.otroNombre,
                          girando: _girando,
                          cayo: _cayo,
                          onGirar: _girar,
                        )
                      : q == null
                      ? const Center(child: CircularProgressIndicator())
                      : _Pregunta(
                          q: q,
                          r: _r,
                          elegida: _elegida,
                          restante: _restante,
                          categoria: widget.juego.ruleta ? categoria : null,
                          onElegir: _responder,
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

class _SinConexion extends StatelessWidget {
  const _SinConexion({required this.onReintentar});

  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SinCopiaAviso(
            texto: Interfaz.t(
              'desafio.turno_screen.se_corto_la_conexion_vuelve',
              'Se cortó la conexión. Vuelve a intentar antes de que se termine el tiempo de la pregunta.',
            ),
          ),
          AppButton(
            id: 'desafio.turno_screen.reintentar',
            label: Interfaz.t(
              'desafio.turno_screen.reintentar_2',
              'Reintentar',
            ),
            color: PlayfulColors.green,
            onPressed: onReintentar,
          ),
        ],
      ),
    );
  }
}

class _Pregunta extends StatelessWidget {
  const _Pregunta({
    required this.q,
    required this.r,
    required this.elegida,
    required this.restante,
    required this.categoria,
    required this.onElegir,
  });

  final PreguntaDesafio q;
  final RespuestaDesafio? r;
  final int? elegida;
  final double restante;
  final RouletteCategory? categoria;
  final ValueChanged<int> onElegir;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final borde = playful ? PlayfulColors.outline : AppColors.goldSoft;
    final characterId = AppScope.of(context).mascot?.characterId ?? 'ovejita';
    final r = this.r;
    final fraccion = (restante / q.segundos).clamp(0.0, 1.0);
    final colorReloj = fraccion > 0.5
        ? PlayfulColors.green
        : (fraccion > 0.25 ? PlayfulColors.yellow : PlayfulColors.red);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        // Pregunta, aciertos y reloj, sobre tarjeta blanca.
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borde, width: playful ? 3 : 1),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    Interfaz.f(
                      'desafio.turno_screen.pregunta',
                      'Pregunta {1}',
                      [q.numero],
                    ),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    Interfaz.f(
                      'desafio.turno_screen.aciertos',
                      'Aciertos: {1}',
                      [r?.aciertos ?? q.aciertos],
                    ),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: r == null ? fraccion : 0,
                  minHeight: 10,
                  backgroundColor: AppColors.apagado,
                  color: colorReloj,
                ),
              ),
            ],
          ),
        ),
        if (categoria != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 14),
            decoration: BoxDecoration(
              color: categoria!.color,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borde, width: playful ? 2.5 : 1),
            ),
            child: SceneText(categoria!.name, fontSize: 20),
          ),
        ],
        const SizedBox(height: 8),
        Center(
          child: MascotAvatar(
            characterId: characterId,
            mood: r == null
                ? MascotMood.thinking
                : (r.correcta
                      ? MascotMood.celebrating
                      : MascotMood.wrongAnswer),
            size: 120,
          ),
        ),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: borde, width: playful ? 3 : 1.5),
          ),
          child: Text(
            q.pregunta,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              height: 1.3,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < q.opciones.length; i++) ...[
          _Opcion(
            texto: q.opciones[i],
            letra: String.fromCharCode(65 + i),
            estado: r == null
                ? (elegida == i ? _Estado.elegida : _Estado.normal)
                : i == r.correctIndex
                ? _Estado.correcta
                : (elegida == i ? _Estado.mal : _Estado.apagada),
            onTap: () => onElegir(i),
          ),
          const SizedBox(height: 10),
        ],
        if (r != null && !r.correcta)
          SceneText(
            r.aTiempo
                ? Interfaz.t(
                    'desafio.turno_screen.uy_esa_no_era',
                    '¡Uy! Esa no era.',
                  )
                : Interfaz.t(
                    'desafio.turno_screen.se_termino_el_tiempo',
                    '¡Se terminó el tiempo!',
                  ),
            fontSize: 20,
          ),
      ],
    );
  }
}

enum _Estado { normal, elegida, correcta, mal, apagada }

/// Opción de respuesta, con los mismos colores que la ruleta.
class _Opcion extends StatelessWidget {
  const _Opcion({
    required this.texto,
    required this.letra,
    required this.estado,
    required this.onTap,
  });

  final String texto;
  final String letra;
  final _Estado estado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final (Color fondo, Color letraColor) = switch (estado) {
      _Estado.correcta => (const Color(0xFF2E7D32), Colors.white),
      _Estado.mal => (const Color(0xFFC62828), Colors.white),
      _Estado.elegida => (const Color(0xFFFFF3C4), AppColors.textPrimary),
      _Estado.apagada => (const Color(0xFFF1EEE8), AppColors.textSecondary),
      _Estado.normal => (Colors.white, AppColors.textPrimary),
    };
    return Material(
      color: fondo,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.gold,
          width: playful ? 2.5 : 1.5,
        ),
      ),
      child: BotonServidor(
        id: 'desafio.turno_screen.toque_toque',
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Text(
                  letra,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: letraColor,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    texto,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: letraColor,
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
}
