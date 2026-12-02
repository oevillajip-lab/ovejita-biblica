import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/economy_icons.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/errores/errores.dart';
import 'bible_repository.dart';
import '../../core/sound/sonidos.dart';

/// Leer para ganar una Lámpara (jóvenes y adultos): un capítulo al azar que
/// todavía no leyó, en un recuadro con temporizador. Al terminar el tiempo
/// se habilita "OK" y recibe la Lámpara; el capítulo queda marcado.
class LecturaLamparaScreen extends StatefulWidget {
  const LecturaLamparaScreen({super.key});

  @override
  State<LecturaLamparaScreen> createState() => _LecturaLamparaScreenState();
}

class _LecturaLamparaScreenState extends State<LecturaLamparaScreen> {
  /// La versión que eligió el jugador.
  BibleRepository _repo = BibleRepository();
  BibleBook? _libro;
  int _capitulo = 1;
  List<BibleVerse>? _versos;
  LecturaEnCurso? _lectura;
  Timer? _reloj;
  int _faltan = 25;
  bool _enviando = false;
  bool _todosLeidos = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _elegir());
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  /// Un capítulo al azar de toda la Biblia que todavía no leyó.
  Future<void> _elegir() async {
    final app = AppScope.of(context);
    _repo = await BibleRepository.elegida(app.preferences);
    List<BibleBook> libros;
    try {
      libros = await _repo.books();
    } catch (fallo, pila) {
      // La elegida todavía no se descargó: la que viene en el juego.
      Errores.anotar(fallo, pila, 'lectura_lampara_screen.elegir');
      _repo = BibleRepository();
      libros = await _repo.books();
    }
    final leidos = app.capitulosLeidos;
    final libres = <(BibleBook, int)>[
      for (final b in libros)
        for (var c = 1; c <= b.chapters; c++)
          if (!leidos.contains('${b.id}:$c')) (b, c),
    ];
    _todosLeidos = libres.isEmpty;
    final rnd = math.Random();
    final (libro, capitulo) = libres.isNotEmpty
        ? libres[rnd.nextInt(libres.length)]
        : () {
            final b = libros[rnd.nextInt(libros.length)];
            return (b, 1 + rnd.nextInt(b.chapters));
          }();
    final versos = await _repo.chapter(libro.id, capitulo);
    if (!mounted) return;
    final lectura = await app.empezarLectura(
      'capitulo',
      '${libro.id}:$capitulo',
    );
    if (!mounted) return;
    setState(() {
      _libro = libro;
      _capitulo = capitulo;
      _versos = versos;
      _lectura = lectura;
      _faltan = lectura.segundos;
    });
    _reloj = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _faltan = math.max(0, _faltan - 1));
      if (_faltan == 0) t.cancel();
    });
  }

  Future<void> _ok() async {
    final lectura = _lectura;
    if (lectura == null) return;
    setState(() => _enviando = true);
    final premio = await AppScope.of(context).terminarLectura(lectura);
    if (!mounted) return;
    setState(() => _enviando = false);
    if (premio == PremioLectura.lampara) {
      unawaited(Sonidos.instance.tocar('lampara'));
    }
    await showGameDialog(
      context,
      title: switch (premio) {
        PremioLectura.lampara => '¡Ganaste una Lámpara!',
        PremioLectura.pendiente => '¡Leíste el capítulo!',
        PremioLectura.ninguno => '¡Leíste el capítulo!',
      },
      message: switch (premio) {
        PremioLectura.lampara =>
          '${_libro!.name} $_capitulo quedó marcado en tu Biblia.',
        PremioLectura.pendiente =>
          'Tu Lámpara llega cuando vuelvas a tener conexión.',
        PremioLectura.ninguno =>
          'Quedó marcado en tu Biblia. Por hoy ya ganaste todas las '
              'Lámparas por leer.',
      },
      picture: LamparaIcon(size: 90, lit: premio != PremioLectura.ninguno),
      confirmLabel: '¡Genial!',
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final ninos = AppStyleData.of(context).isPlayful;
    final versos = _versos;
    final libro = _libro;
    final total = _lectura?.segundos ?? 25;
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              const GameTopBar(title: 'Leer y ganar'),
              Expanded(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFDF7),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: ninos ? PlayfulColors.outline : AppColors.goldSoft,
                      width: ninos ? 3 : 1.5,
                    ),
                  ),
                  child: versos == null || libro == null
                      ? const Center(child: CircularProgressIndicator())
                      : Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${libro.name} $_capitulo',
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  _Reloj(faltan: _faltan, total: total),
                                ],
                              ),
                            ),
                            if (_todosLeidos)
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 18),
                                child: Text(
                                  '¡Ya leíste toda la Biblia! Este es uno para '
                                  'repasar.',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            Expanded(
                              child: ListView(
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  4,
                                  18,
                                  18,
                                ),
                                children: [
                                  for (final v in versos)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: Text.rich(
                                        TextSpan(
                                          children: [
                                            TextSpan(
                                              text: '${v.number} ',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.gold,
                                              ),
                                            ),
                                            TextSpan(text: v.text),
                                          ],
                                        ),
                                        style: const TextStyle(
                                          fontSize: 18,
                                          height: 1.45,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: AppButton(
                  label: _faltan > 0 ? 'Lee… faltan $_faltan s' : 'OK',
                  color: PlayfulColors.green,
                  busy: _enviando,
                  icon: const LamparaIcon(size: 26),
                  onPressed: _faltan > 0 || _lectura == null || _enviando
                      ? null
                      : _ok,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reloj redondo que se va llenando hasta que se puede tocar "OK".
class _Reloj extends StatelessWidget {
  const _Reloj({required this.faltan, required this.total});

  final int faltan;
  final int total;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 56,
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: total == 0 ? 1 : 1 - faltan / total,
              strokeWidth: 6,
              backgroundColor: const Color(0xFFF1EBDD),
              color: faltan == 0 ? AppColors.success : AppColors.gold,
            ),
          ),
          faltan == 0
              ? const Icon(Icons.check_rounded, color: AppColors.success)
              : Text(
                  '$faltan',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
                ),
        ],
      ),
    );
  }
}
