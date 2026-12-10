import 'package:material_ui/material_ui.dart';

import '../../core/ui/app_background.dart';
import '../../core/ui/game_dialog.dart';

import '../../core/app_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_button.dart';
import '../../features/adventure/adventure_map.dart';
import '../trivia/trivia_repository.dart';
import '../comun/game_common.dart';
import '../../core/errores/errores.dart';
import '../../core/app_state.dart';
import '../../core/interfaz/interfaz.dart';

/// Preguntas de la parada. Llegan del servidor (de los libros de la zona y
/// sin repetir las vistas en 7 días); si no hay conexión se usan las de la
/// zona que vienen en la app. Cada pregunta tiene reloj.
class TriviaStopGame extends StatefulWidget {
  const TriviaStopGame({
    super.key,
    required this.questions,
    required this.onFinish,
    this.books = const [],
    this.formats,
    this.count = 3,
    this.seconds = 20,
    this.title,
  });

  /// Preguntas de respaldo (sin conexión).
  final List<ZoneQuestion> questions;
  final GameFinished onFinish;

  /// Libros de la zona (ids como GEN, EXO...).
  final List<String> books;

  /// Tipos de pregunta (`opciones`, `verdadero_falso`, `completar`,
  /// `quien_dijo`); null = cualquiera.
  final List<String>? formats;
  final int count;
  final int seconds;

  /// Consigna arriba ("Verdadero o falso"...). Si es null, "Pregunta 1 de 3".
  final String? title;

  @override
  State<TriviaStopGame> createState() => _TriviaStopGameState();
}

class _Q {
  _Q(this.id, this.question, this.options, this.correct, this.reference);

  /// null = pregunta local (se corrige en el teléfono, sin premios).
  final int? id;
  final String question;
  final List<String> options;
  int? correct;
  String reference;
}

class _TriviaStopGameState extends State<TriviaStopGame> {
  List<_Q>? _qs;
  TriviaRepository? _repo;
  int _i = 0;
  int? _chosen;
  bool _sending = false;
  int _right = 0;
  int _clock = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_repo == null) {
      final app = AppScope.of(context);
      _repo = TriviaRepository(
        app.client,
        alAnotar: app.anotarRespuestaSinConexion,
        sinConexion: () => app.offline,
      );
      _load();
    }
  }

  Future<void> _load() async {
    List<_Q> qs = const [];
    try {
      final round = await _repo!.fetchRound(
        size: widget.count,
        books: widget.books.isEmpty ? null : widget.books,
        formats: widget.formats,
      );
      qs = [
        for (final q in round)
          _Q(q.id, q.question, q.options, null, q.reference ?? ''),
      ];
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'mayores_games.load');
    }
    if (qs.isEmpty) {
      qs = [
        for (final q in (widget.questions.toList()..shuffle()).take(
          widget.count,
        ))
          _Q(null, q.question, q.options, q.correct, q.reference),
      ];
    }
    if (!mounted) return;
    if (qs.isEmpty) {
      widget.onFinish(1);
      return;
    }
    setState(() => _qs = qs);
  }

  Future<void> _choose(int k) async {
    final q = _qs![_i];
    if (_chosen != null || _sending) return;
    if (q.id == null) {
      setState(() {
        _chosen = k;
        if (k == q.correct) _right++;
      });
      return;
    }
    setState(() => _sending = true);
    try {
      final a = await _repo!.answer(q.id!, k);
      if (!mounted) return;
      AppScope.of(context).applyTotals(a.totals);
      setState(() {
        q.correct = a.correctIndex;
        q.reference = a.reference ?? q.reference;
        _chosen = k;
        _sending = false;
        if (a.correct) _right++;
      });
      if (a.aviso case final aviso?) showGameToast(context, aviso);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'mayores_games.choose');
      if (!mounted) return;
      // Se cortó internet: sigue con preguntas del teléfono.
      if (fallo is SinConexionTrivia) {
        final resto = await _repo!.preguntasDelTelefono(
          _qs!.length - _i,
          books: widget.books.isEmpty ? null : widget.books,
          formats: widget.formats,
        );
        if (!mounted) return;
        if (resto.isNotEmpty) {
          setState(() {
            _qs = [
              ..._qs!.sublist(0, _i),
              for (final q in resto)
                _Q(q.id, q.question, q.options, null, q.reference ?? ''),
            ];
            _sending = false;
            _clock++;
          });
          showGameToast(context, textoSeguimosSinConexion());
          return;
        }
      }
      setState(() => _sending = false);
      showGameToast(
        context,
        Interfaz.t(
          'mayores.mayores_games.no_hay_conexion_intenta_de_n',
          'No hay conexión. Intenta de nuevo.',
        ),
      );
    }
  }

  void _next() {
    if (_i + 1 >= _qs!.length) {
      final ratio = _right / _qs!.length;
      widget.onFinish(
        ratio >= 0.99 ? 3 : (ratio >= 0.6 ? 2 : (ratio > 0 ? 1 : 0)),
      );
    } else {
      setState(() {
        _i++;
        _chosen = null;
        _clock++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final qs = _qs;
    if (qs == null) return const Center(child: CircularProgressIndicator());
    final q = qs[_i];
    return Column(
      children: [
        GamePrompt(
          widget.title == null
              ? Interfaz.f(
                  'mayores.mayores_games.pregunta_de',
                  'Pregunta {1} de {2}',
                  [_i + 1, qs.length],
                )
              : Interfaz.f('mayores.mayores_games.de', '{1}  ·  {2} de {3}', [
                  widget.title,
                  _i + 1,
                  qs.length,
                ]),
        ),
        GameClock(
          key: ValueKey('reloj$_clock'),
          seconds: widget.seconds,
          running: _chosen == null && !_sending,
          onEnd: () {
            if (_chosen == null) _choose(TriviaRepository.timeoutChoice);
          },
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              _Card(
                child: Text(
                  q.question,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              for (var k = 0; k < q.options.length; k++) ...[
                _Choice(
                  text: q.options[k],
                  state: _chosen == null
                      ? 0
                      : k == q.correct
                      ? 1
                      : (k == _chosen ? 2 : 3),
                  onTap: () => _choose(k),
                ),
                const SizedBox(height: 10),
              ],
              if (_chosen != null) ...[
                if (_chosen == TriviaRepository.timeoutChoice)
                  Padding(
                    padding: EdgeInsets.only(bottom: 6),
                    child: Text(
                      Interfaz.t(
                        'mayores.mayores_games.se_acabo_el_tiempo',
                        '¡Se acabó el tiempo!',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFC62828),
                      ),
                    ),
                  ),
                Text(
                  q.reference,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: TextoFondo.suave(context),
                  ),
                ),
              ],
            ],
          ),
        ),
        // «Siguiente» fijo abajo, siempre a la vista aunque la pregunta sea
        // larga (lo que se desliza es la pregunta, no el botón).
        if (_chosen != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: AppButton(
              id: 'mayores.mayores_games.siguiente',
              label: _i + 1 >= qs.length
                  ? Interfaz.t('mayores.mayores_games.terminar', 'Terminar')
                  : Interfaz.t(
                      'mayores.mayores_games.siguiente_texto',
                      'Siguiente',
                    ),
              color: PlayfulColors.green,
              onPressed: _next,
            ),
          ),
      ],
    );
  }
}

/// Jóvenes y adultos: ordenar los hechos de la zona arrastrándolos.
class OrdenarGame extends StatefulWidget {
  const OrdenarGame({
    super.key,
    required this.events,
    required this.onFinish,
    this.seconds = 75,
  });

  /// Hechos en el orden correcto.
  final List<String> events;
  final GameFinished onFinish;
  final int seconds;

  @override
  State<OrdenarGame> createState() => _OrdenarGameState();
}

class _OrdenarGameState extends State<OrdenarGame> {
  late final List<String> _items = _shuffled();
  int? _picked;
  int _tries = 0;

  void _tap(int i) {
    if (_over) return;
    setState(() {
      _ok = null;
      final p = _picked;
      if (p == null) {
        _picked = i;
      } else {
        if (p != i) {
          final t = _items[p];
          _items[p] = _items[i];
          _items[i] = t;
        }
        _picked = null;
      }
    });
  }

  bool? _ok;
  bool _over = false;

  void _timeUp() {
    if (_over) return;
    _over = true;
    var right = 0;
    for (var i = 0; i < _items.length; i++) {
      if (_items[i] == widget.events[i]) right++;
    }
    setState(() => _ok = false);
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) widget.onFinish(right * 2 >= _items.length ? 1 : 0);
    });
  }

  List<String> _shuffled() {
    final list = widget.events.toList();
    do {
      list.shuffle();
    } while (list.length > 1 && _same(list));
    return list;
  }

  bool _same(List<String> l) {
    for (var i = 0; i < l.length; i++) {
      if (l[i] != widget.events[i]) return false;
    }
    return true;
  }

  void _check() {
    _tries++;
    if (_over) return;
    final ok = _same(_items);
    setState(() => _ok = ok);
    if (ok) {
      _over = true;
      Future.delayed(const Duration(milliseconds: 700), () {
        if (mounted) widget.onFinish(_tries == 1 ? 3 : (_tries == 2 ? 2 : 1));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        GamePrompt(
          Interfaz.t(
            'mayores.mayores_games.toca_dos_hechos_para_cambiarlos_de',
            'Toca dos hechos para cambiarlos de lugar: el primero arriba',
          ),
        ),
        GameClock(seconds: widget.seconds, running: !_over, onEnd: _timeUp),
        Expanded(
          // Tocar uno lo elige; tocar otro los cambia de lugar (solo esos dos).
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (var i = 0; i < _items.length; i++)
                Padding(
                  key: ValueKey(_items[i]),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _tap(i),
                    child: AnimatedScale(
                      scale: _picked == i ? 1.03 : 1,
                      duration: const Duration(milliseconds: 120),
                      child: _Card(
                        color: _picked == i
                            ? const Color(0xFFFFF1C2)
                            : _ok == null
                            ? Colors.white
                            : (_items[i] == widget.events[i]
                                  ? const Color(0xFFDFF5D8)
                                  : const Color(0xFFFDE0DE)),
                        child: Row(
                          children: [
                            Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.gold,
                                fontSize: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _items[i],
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            Icon(
                              _picked == i
                                  ? Icons.touch_app_rounded
                                  : Icons.swap_vert_rounded,
                              color: _picked == i
                                  ? AppColors.gold
                                  : AppColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: AppButton(
            id: 'mayores.mayores_games.comprobar',
            label: Interfaz.t('mayores.mayores_games.comprobar_2', 'Comprobar'),
            color: PlayfulColors.green,
            onPressed: _check,
          ),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.color = Colors.white});

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 2.5 : 1,
        ),
      ),
      child: child,
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.text, required this.state, required this.onTap});

  final String text;

  /// 0 normal, 1 correcta, 2 elegida mal, 3 apagada.
  final int state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (state) {
      1 => (const Color(0xFF2E7D32), Colors.white),
      2 => (const Color(0xFFC62828), Colors.white),
      3 => (const Color(0xFFF1EEE8), AppColors.textSecondary),
      _ => (Colors.white, AppColors.textPrimary),
    };
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.goldSoft, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}
