import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/push/push_service.dart';
import '../../core/sound/musica.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/scene_text.dart';
import '../mascot/mascot_avatar.dart';
import '../../games/bloques/bloques_game.dart';
import '../../games/comun/game_kit.dart';
import '../../games/honda/honda_game.dart';
import '../../games/laberinto/laberinto_game.dart';
import '../../games/rebano/rebano_game.dart';
import '../../games/memoria/memoria_game.dart';
import 'desafio_repository.dart';
import 'resultado_screen.dart';
import 'turno_screen.dart';
import '../../core/errores/errores.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';

/// Pantalla del turno según el juego: preguntas o minijuego.
Widget pantallaDeTurno({
  required int desafioId,
  required JuegoDesafio juego,
  required String otroNombre,
}) => juego.esMinijuego
    ? MiniTurnoScreen(
        desafioId: desafioId,
        juego: juego,
        otroNombre: otroNombre,
      )
    : TurnoScreen(desafioId: desafioId, juego: juego, otroNombre: otroNombre);

/// Mi turno de un desafío de minijuego: explica cómo se gana, pide al
/// servidor el escenario (el mismo para los dos) y juega una sola partida.
/// Salir en medio (atrás o dejar la app) es abandonar: se pierde.
class MiniTurnoScreen extends StatefulWidget {
  const MiniTurnoScreen({
    super.key,
    required this.desafioId,
    required this.juego,
    required this.otroNombre,
  });

  final int desafioId;
  final JuegoDesafio juego;
  final String otroNombre;

  @override
  State<MiniTurnoScreen> createState() => _MiniTurnoScreenState();
}

enum _Fase { antes, cargando, jugando, enviando, sinEnviar }

class _MiniTurnoScreenState extends State<MiniTurnoScreen> {
  DesafioRepository? _repo;
  _Fase _fase = _Fase.antes;
  AppLifecycleListener? _vida;

  // Lo que manda el servidor al empezar.
  int? _semilla;
  int _nivelEdad = 2;
  Map<String, dynamic> _datos = const {};

  /// Marca lista para mandar (se guarda si falla la conexión).
  MarcaDesafio? _marca;
  bool _cerrado = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_repo == null) {
      _repo = DesafioRepository(AppScope.of(context).client);
      // Dejar la app en medio de la partida es abandonar.
      _vida = AppLifecycleListener(
        onPause: () {
          if (_fase == _Fase.jugando) unawaited(_abandonar());
        },
      );
      unawaited(Musica.instance.entrar(widget.juego.id));
    }
  }

  @override
  void dispose() {
    _vida?.dispose();
    unawaited(Musica.instance.volverAlFondo());
    super.dispose();
  }

  int _dato(String k, int defecto) => (_datos[k] as num?)?.toInt() ?? defecto;

  Future<void> _empezar() async {
    setState(() => _fase = _Fase.cargando);
    Map<String, dynamic> r;
    try {
      r = await _repo!.miniEmpezar(widget.desafioId);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'mini_turno_screen.empezar');
      if (!mounted) return;
      setState(() => _fase = _Fase.antes);
      await mostrarAvisoConexion(context);
      return;
    }
    if (!mounted) return;
    if (r['ok'] != true) {
      // Ya había empezado (cuenta como abandono) o ya no le toca.
      final d = r['id'] != null
          ? Desafio(r)
          : await _repo!.ver(widget.desafioId);
      if (!mounted) return;
      if (d != null) {
        if (r['reason'] == 'abandonado') _avisar();
        _irAlResultado(d);
      } else {
        Navigator.of(context).pop();
      }
      return;
    }
    setState(() {
      _semilla = (r['semilla'] as num?)?.toInt();
      _nivelEdad = (r['nivel_edad'] as num?)?.toInt() ?? 2;
      _datos = r['datos'] is Map
          ? Map<String, dynamic>.from(r['datos'] as Map)
          : const {};
      _fase = _Fase.jugando;
    });
  }

  void _terminado(MarcaDesafio marca) {
    _marca = marca;
    unawaited(_enviar());
  }

  Future<void> _enviar() async {
    final marca = _marca;
    if (marca == null || _cerrado) return;
    setState(() => _fase = _Fase.enviando);
    Desafio? d;
    try {
      d = await _repo!.miniTerminar(widget.desafioId, marca);
      d ??= await _repo!.ver(widget.desafioId);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'mini_turno_screen.enviar');
      if (mounted) setState(() => _fase = _Fase.sinEnviar);
      return;
    }
    if (!mounted) return;
    if (d == null) {
      Navigator.of(context).pop();
      return;
    }
    _avisar();
    _irAlResultado(d);
  }

  Future<void> _abandonar() async {
    if (_cerrado) return;
    _cerrado = true;
    Desafio? d;
    try {
      d = await _repo!.abandonar(widget.desafioId);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'mini_turno_screen.abandonar');
      // Sin conexión: el servidor cierra la partida cuando pasa su tiempo.
    }
    if (d != null) _avisar();
    if (mounted && d != null) _irAlResultado(d);
  }

  /// Le avisa al otro jugador: le toca, terminó o abandoné.
  void _avisar() => unawaited(
    PushService.notify('desafio', {'desafio_id': widget.desafioId}),
  );

  Future<void> _quiereSalir() async {
    final salir = await showGameDialog(
      context,
      title: Interfaz.t(
        'desafio.mini_turno_screen.abandonar_el_desafio',
        '¿Abandonar el desafío?',
      ),
      message: Interfaz.f(
        'desafio.mini_turno_screen.si_sales_ahora_pierdes_la_partida',
        'Si sales ahora pierdes la partida y gana {1}.',
        [widget.otroNombre],
      ),
      confirmLabel: Interfaz.t(
        'desafio.mini_turno_screen.salir_y_perder',
        'Salir y perder',
      ),
      cancelLabel: Interfaz.t(
        'desafio.mini_turno_screen.seguir_jugando',
        'Seguir jugando',
      ),
      confirmColor: PlayfulColors.red,
    );
    if (salir && mounted) await _abandonar();
  }

  void _irAlResultado(Desafio d) {
    _cerrado = true;
    unawaited(
      Navigator.of(context).pushReplacement(
        RutaServidor<void>(builder: (_) => ResultadoScreen(desafio: d)),
      ),
    );
  }

  /// El juego en modo desafío, con la semilla y la dificultad del grupo.
  Widget _juego() {
    void sinPremio(
      int _, {
      required int level,
      int espigas = 0,
      int talentos = 0,
      int lamps = 0,
      Map<String, int> datos = const {},
    }) {}
    return switch (widget.juego) {
      JuegoDesafio.laberinto => LaberintoGame(
        ageLevel: _nivelEdad,
        startLevel: _dato('nivel', 4),
        showIntro: false,
        semilla: _semilla,
        onRun: sinPremio,
        onDesafio: _terminado,
      ),
      JuegoDesafio.memoria => MemoriaGame(
        pairs: _nivelEdad <= 1
            ? _dato('parejas_ninos', 6)
            : _dato('parejas_mayores', 10),
        seconds: _dato('max_seg', 180),
        semilla: _semilla,
        onFinish: (_) {},
        onDesafio: _terminado,
      ),
      JuegoDesafio.bloques => BloquesGame(
        level: _nivelEdad,
        startLevel: _dato('nivel', 1),
        semilla: _semilla,
        maxSegundos: _dato('max_seg', 900),
        onFinish: (_) {},
        onDesafio: _terminado,
      ),
      JuegoDesafio.honda => HondaGame(
        level: _nivelEdad,
        showIntro: false,
        semilla: _semilla,
        datosDesafio: _datos,
        onFinish: (_) {},
        onDesafio: _terminado,
      ),
      JuegoDesafio.rebano => RebanoGame(
        ageLevel: _nivelEdad,
        startLevel: 1,
        showIntro: false,
        semilla: _semilla,
        segundosDesafio: _dato('segundos', 60),
        onRun: sinPremio,
        onDesafio: _terminado,
      ),
      JuegoDesafio.trivia || JuegoDesafio.girar => const SizedBox.shrink(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final jugando = _fase == _Fase.jugando;
    return PopScope(
      canPop: !jugando && _fase != _Fase.enviando,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && jugando) unawaited(_quiereSalir());
      },
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.f(
                    'desafio.mini_turno_screen.desafio',
                    'Desafío · {1}',
                    [widget.juego.nombre],
                  ),
                  showHome: false,
                ),
                Expanded(
                  child: switch (_fase) {
                    _Fase.antes => _Antes(
                      juego: widget.juego,
                      otroNombre: widget.otroNombre,
                      onJugar: _empezar,
                    ),
                    _Fase.cargando || _Fase.enviando => const Center(
                      child: CircularProgressIndicator(),
                    ),
                    _Fase.jugando => _juego(),
                    _Fase.sinEnviar => _SinEnviar(onReintentar: _enviar),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Antes de jugar: cómo se gana y que salir es perder.
class _Antes extends StatelessWidget {
  const _Antes({
    required this.juego,
    required this.otroNombre,
    required this.onJugar,
  });

  final JuegoDesafio juego;
  final String otroNombre;
  final VoidCallback onJugar;

  @override
  Widget build(BuildContext context) {
    final characterId = AppScope.of(context).mascot?.characterId ?? 'ovejita';
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        Center(
          child: MascotAvatar(
            characterId: characterId,
            mood: MascotMood.playing,
            size: 150,
          ),
        ),
        SceneText(
          Interfaz.f('desafio.mini_turno_screen.contra', 'Contra {1}', [
            otroNombre,
          ]),
          fontSize: 26,
        ),
        const SizedBox(height: 8),
        SceneText(juego.reglas, fontSize: 17, fontWeight: FontWeight.w600),
        const SizedBox(height: 8),
        SceneText(
          Interfaz.t(
            'desafio.mini_turno_screen.se_juega_una_sola_vez_si_sal',
            'Se juega una sola vez. Si sales en medio de la partida, pierdes.',
          ),
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        const SizedBox(height: 20),
        AppButton(
          id: 'desafio.mini_turno_screen.a_jugar',
          label: Interfaz.t('desafio.mini_turno_screen.a_jugar_2', '¡A jugar!'),
          color: PlayfulColors.green,
          onPressed: onJugar,
        ),
      ],
    );
  }
}

/// Terminó la partida pero no se pudo mandar la marca.
class _SinEnviar extends StatelessWidget {
  const _SinEnviar({required this.onReintentar});

  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SinConexionDibujo(size: 90),
          const SizedBox(height: 12),
          SceneText(
            Interfaz.t(
              'desafio.mini_turno_screen.terminaste_pero_no_hay_conex',
              'Terminaste, pero no hay conexión para mandar tu marca.',
            ),
            fontSize: 18,
          ),
          const SizedBox(height: 16),
          AppButton(
            id: 'desafio.mini_turno_screen.mandar_de_nuevo',
            label: Interfaz.t(
              'desafio.mini_turno_screen.mandar_de_nuevo_2',
              'Mandar de nuevo',
            ),
            color: PlayfulColors.blue,
            onPressed: onReintentar,
          ),
        ],
      ),
    ),
  );
}
