import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/content/historias.dart';
import '../../core/content/personajes.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../mascot/mascot_avatar.dart';
import '../../core/resources/recursos.dart';
import '../../core/sound/voz.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Reproduce una mini historia: la escena de fondo suave, los personajes
/// aparecen con un saltito y hablan con un globito. La ovejita la va
/// narrando sola (se apaga con el parlante del globito) y pasa al siguiente
/// momento cuando termina de leer; también avanza tocando.
class StoryPlayer extends StatefulWidget {
  const StoryPlayer({
    super.key,
    required this.historia,
    required this.onFinish,
    this.minSeconds = 4,
    this.autoSeconds = 8,
  });

  final Historia historia;
  final VoidCallback onFinish;

  /// Tiempo mínimo en cada momento antes de poder pasar.
  final int minSeconds;

  /// Pasa solo al siguiente momento después de este tiempo.
  final int autoSeconds;

  @override
  State<StoryPlayer> createState() => _StoryPlayerState();
}

class _StoryPlayerState extends State<StoryPlayer> {
  int _i = 0;
  bool _canNext = false;
  Timer? _min;
  Timer? _auto;

  List<Momento> get _m => widget.historia.momentos;

  /// Quién narra (para callar solo lo de esta historia).
  final _narrador = Object();

  @override
  void initState() {
    super.initState();
    Voz.instancia.narrar.addListener(_narrarCambio);
    _arm();
    WidgetsBinding.instance.addPostFrameCallback((_) => _narrar());
  }

  void _arm() {
    _min?.cancel();
    _auto?.cancel();
    _canNext = false;
    _min = Timer(Duration(seconds: widget.minSeconds), () {
      if (mounted) setState(() => _canNext = true);
    });
    // Narrando, el momento dura lo que tarda en leerse (pasa al terminar);
    // este tiempo queda por si la voz del teléfono no avisa.
    final palabras = _m[_i].texto.split(RegExp(r'\s+')).length;
    final segundos = Voz.instancia.narrar.value
        ? math.max(widget.autoSeconds, (palabras * 0.6).ceil() + 4)
        : widget.autoSeconds;
    _auto = Timer(Duration(seconds: segundos), _next);
  }

  /// Lee el momento actual y, si lo leyó entero, pasa al siguiente.
  void _narrar() {
    if (!mounted || !Voz.instancia.narrar.value) return;
    final i = _i;
    Voz.instancia.leer(_m[i].texto, duenio: _narrador).then((entero) {
      if (!entero || !mounted || _i != i) return;
      _auto?.cancel();
      _auto = Timer(const Duration(milliseconds: 1200), _next);
    });
  }

  /// Se prendió o apagó la narración desde el parlante.
  void _narrarCambio() {
    if (!mounted) return;
    setState(_arm);
    if (Voz.instancia.narrar.value) {
      _narrar();
    } else {
      Voz.instancia.callarSiEs(_narrador);
    }
  }

  void _next() {
    if (!mounted) return;
    Voz.instancia.callarSiEs(_narrador);
    if (_i >= _m.length - 1) {
      _min?.cancel();
      _auto?.cancel();
      widget.onFinish();
      return;
    }
    setState(() {
      _i++;
      _arm();
    });
    _narrar();
  }

  @override
  void dispose() {
    Voz.instancia.narrar.removeListener(_narrarCambio);
    Voz.instancia.callarSiEs(_narrador);
    _min?.cancel();
    _auto?.cancel();
    super.dispose();
  }

  /// Personajes en escena: los que ya hablaron, hasta 3 (el último al frente).
  List<String> get _onStage {
    final seen = <String>[];
    for (var k = 0; k <= _i; k++) {
      final q = _m[k].quien;
      if (q == null) continue;
      seen.remove(q);
      seen.add(q);
    }
    return seen.length > 3 ? seen.sublist(seen.length - 3) : seen;
  }

  @override
  Widget build(BuildContext context) {
    final m = _m[_i];
    final bg = m.fondo ?? widget.historia.fondo;
    final stage = _onStage;
    final speaker = m.quien;
    final characterId = AppScope.of(context).mascot?.characterId ?? 'ovejita';
    return BotonServidor(
      id: 'story.story_player.toque_assets_personajes_id_png',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _canNext ? _next : null,
        child: LayoutBuilder(
          builder: (context, box) {
            final charH = box.maxHeight * 0.42;
            return Stack(
              children: [
                // Escena de fondo, suave para que resalten los personajes.
                Positioned.fill(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 700),
                    child: Opacity(
                      key: ValueKey(bg),
                      opacity: 0.45,
                      child: Image(
                        image: Recursos.instance.imagen(bg),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0x00FFFFFF),
                          Colors.white.withValues(alpha: 0.55),
                        ],
                      ),
                    ),
                  ),
                ),
                // Personajes.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 54,
                  height: charH,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final id in stage)
                        Expanded(
                          child: _PopIn(
                            key: ValueKey(id),
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 300),
                              opacity: speaker == null || speaker == id
                                  ? 1
                                  : 0.6,
                              child: AnimatedScale(
                                duration: const Duration(milliseconds: 300),
                                scale: speaker == id ? 1.08 : 0.92,
                                alignment: Alignment.bottomCenter,
                                child: Image(
                                  image: Recursos.instance.imagen(
                                    'assets/personajes/$id.png',
                                  ),
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                // Globito de texto.
                Positioned(
                  left: 14,
                  right: 14,
                  top: 14,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    transitionBuilder: (c, a) => FadeTransition(
                      opacity: a,
                      child: ScaleTransition(scale: a, child: c),
                    ),
                    child: _Bubble(
                      key: ValueKey(_i),
                      name: speaker == null
                          ? null
                          : personajes
                                    .where((p) => p.id == speaker)
                                    .firstOrNull
                                    ?.nombre ??
                                '',
                      text: m.texto,
                    ),
                  ),
                ),
                // Ovi cuenta la historia asomándose desde el costado derecho,
                // en el espacio libre entre el globito y los personajes.
                // El recuadro tiene el alto de la ovejita entera (ladeada), así
                // no se le corta la cabeza; solo se recorta el costado por
                // donde entra.
                Positioned(
                  right: 0,
                  top: box.maxHeight * 0.24,
                  width: 140,
                  height: 215,
                  child: ClipRect(
                    child: AnimatedSlide(
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeOutBack,
                      offset: speaker == null
                          ? const Offset(0.35, 0)
                          : const Offset(1.2, 0),
                      child: Transform.rotate(
                        angle: -0.25,
                        child: MascotAvatar(
                          characterId: characterId,
                          mood: MascotMood.happy,
                          talking: speaker == null,
                          size: 130,
                        ),
                      ),
                    ),
                  ),
                ),
                // Avance.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 12,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var k = 0; k < _m.length; k++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: k == _i ? 22 : 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: k <= _i
                                ? PlayfulColors.orange
                                : const Color(0x66FFFFFF),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: PlayfulColors.outline),
                          ),
                        ),
                      const SizedBox(width: 10),
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 300),
                        opacity: _canNext ? 1 : 0.3,
                        child: Icon(
                          Icons.touch_app_rounded,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({super.key, required this.name, required this.text});

  final String? name;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: PlayfulColors.outline, width: 3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (name != null)
                Expanded(
                  child: Text(
                    name!,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                      color: Color(0xFFB4541E),
                    ),
                  ),
                )
              else
                const Spacer(),
              // La ovejita narra sola; el parlante la calla o la vuelve a
              // prender (queda guardado).
              const _BotonNarrar(),
            ],
          ),
          Text(
            text,
            style: TextStyle(
              fontSize: 19,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Aparece con un saltito y fundido.
class _PopIn extends StatelessWidget {
  const _PopIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeOutBack,
      builder: (context, t, c) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 40 * (1 - t)),
          child: Transform.scale(scale: 0.6 + 0.4 * t, child: c),
        ),
      ),
      child: child,
    );
  }
}

/// Parlante de las historias: prendido narra solo; tachado, en silencio.
class _BotonNarrar extends StatelessWidget {
  const _BotonNarrar();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: Voz.instancia.narrar,
    builder: (context, narrando, _) => BotonServidor(
      id: 'story.story_player.volume_up_rounded',
      child: IconButton(
        tooltip: narrando
            ? Interfaz.t(
                'story.story_player.silenciar_la_narracion',
                'Silenciar la narración',
              )
            : Interfaz.t(
                'story.story_player.narrar_la_historia',
                'Narrar la historia',
              ),
        onPressed: () => unawaited(Voz.instancia.cambiarNarrar(!narrando)),
        icon: Icon(
          narrando ? Icons.volume_up_rounded : Icons.volume_off_rounded,
          size: 26,
          color: narrando ? PlayfulColors.blue : PlayfulColors.red,
        ),
      ),
    ),
  );
}
