import '../../core/guias/ayuda_al_entrar.dart';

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
import '../../core/interfaz/interfaz.dart';

/// Leer para ganar una Lámpara (jóvenes y adultos): una lectura corta
/// (~30 s) de versículos que todavía no leyó, que sugiere el servidor, en un
/// recuadro con temporizador. Al terminar el tiempo se habilita "OK" y
/// recibe la Lámpara; los versículos quedan leídos (y el capítulo, cuando se
/// completa). Sin conexión, un capítulo al azar que no leyó.
class LecturaLamparaScreen extends StatefulWidget {
  const LecturaLamparaScreen({super.key, this.ref, this.tipo = 'capitulo'});

  /// Un capítulo fijo ('JOH:3', del reto del rebaño) o el pasaje del reto
  /// del día ('PSA:23:1-6', con [tipo] 'dia'). Sin [ref], uno al azar.
  final String? ref;
  final String tipo;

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

  /// Versículos del pasaje del reto del día (desde, hasta).
  (int, int)? _rango;

  /// Un capítulo al azar de toda la Biblia que todavía no leyó (o el que se
  /// pidió).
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
    final pedido = widget.ref;
    if (pedido != null) {
      await _abrirPedido(app, libros, pedido, widget.tipo);
      return;
    }
    final sugerida = await _sugerida(app);
    if (!mounted) return;
    if (sugerida != null) {
      await _abrirPedido(app, libros, sugerida, 'pasaje');
      return;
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

  /// La lectura corta que sugiere el servidor ('JOH:1:1-12'), o null sin
  /// conexión o si ya leyó toda la Biblia.
  Future<String?> _sugerida(AppState app) async {
    if (app.offline) return null;
    try {
      final r = await app.client
          .rpc<dynamic>('lectura_sugerida')
          .timeout(const Duration(seconds: 8));
      return r is Map ? r['ref'] as String? : null;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'lectura_lampara_screen.sugerida');
      return null;
    }
  }

  /// Abre el capítulo o pasaje pedido (reto del rebaño, reto del día o la
  /// lectura corta sugerida).
  Future<void> _abrirPedido(
    AppState app,
    List<BibleBook> libros,
    String pedido,
    String tipo,
  ) async {
    final partes = pedido.split(':');
    final libro = libros.where((b) => b.id == partes.first).firstOrNull;
    final capitulo = int.tryParse(partes.length > 1 ? partes[1] : '');
    if (libro == null || capitulo == null) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    var versos = await _repo.chapter(libro.id, capitulo);
    if (partes.length > 2) {
      final r = partes[2].split('-');
      final desde = int.tryParse(r.first) ?? 1;
      final hasta = int.tryParse(r.last) ?? desde;
      _rango = (desde, hasta);
      versos = [
        for (final v in versos)
          if (v.number >= desde && v.number <= hasta) v,
      ];
    }
    if (!mounted) return;
    final lectura = await app.empezarLectura(tipo, pedido);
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
    final semillas = AppScope.of(context).semillasUltimaLectura;
    if (widget.tipo == 'dia') {
      await showGameDialog(
        context,
        title: Interfaz.t(
          'bible.lectura_lampara_screen.leiste_el_reto_del_dia',
          '¡Leíste el reto del día!',
        ),
        message: semillas > 0
            ? Interfaz.f(
                'bible.lectura_lampara_screen.ganaste_semillas_para_tu_rebano',
                'Ganaste {1} semillas para tu rebaño.',
                [semillas],
              )
            : Interfaz.t(
                'bible.lectura_lampara_screen.ya_hiciste_el_reto_de_hoy',
                'Ya hiciste el reto de hoy o no estás en un rebaño: mañana hay otro.',
              ),
        confirmLabel: Interfaz.t(
          'bible.lectura_lampara_screen.genial',
          '¡Genial!',
        ),
      );
      // true: se terminó de leer (quien la abrió lo marca hecho al instante).
      if (mounted) Navigator.of(context).pop(true);
      return;
    }
    if (semillas > 0) {
      showGameToast(
        context,
        Interfaz.f(
          'bible.lectura_lampara_screen.semillas_para_tu_rebano',
          '+{1} semillas para tu rebaño',
          [semillas],
        ),
      );
    }
    await showGameDialog(
      context,
      title: switch (premio) {
        PremioLectura.lampara => Interfaz.t(
          'bible.lectura_lampara_screen.ganaste_una_lampara',
          '¡Ganaste una Lámpara!',
        ),
        PremioLectura.pendiente => Interfaz.f(
          'bible.lectura_lampara_screen.leiste',
          '¡Leíste {1}!',
          [_titulo],
        ),
        PremioLectura.ninguno => Interfaz.f(
          'bible.lectura_lampara_screen.leiste_2',
          '¡Leíste {1}!',
          [_titulo],
        ),
      },
      message: switch (premio) {
        PremioLectura.lampara => Interfaz.f(
          'bible.lectura_lampara_screen.quedo_marcado_en_tu_biblia',
          '{1} quedó marcado en tu Biblia.',
          [_titulo],
        ),
        PremioLectura.pendiente => Interfaz.t(
          'bible.lectura_lampara_screen.tu_lampara_llega_cuando_vuelvas_a',
          'Tu Lámpara llega cuando vuelvas a tener conexión.',
        ),
        PremioLectura.ninguno => Interfaz.t(
          'bible.lectura_lampara_screen.quedo_marcado_en_tu_biblia_por',
          'Quedó marcado en tu Biblia. Por hoy ya ganaste todas las Lámparas por leer.',
        ),
      },
      picture: LamparaIcon(size: 90, lit: premio != PremioLectura.ninguno),
      confirmLabel: Interfaz.t(
        'bible.lectura_lampara_screen.genial_2',
        '¡Genial!',
      ),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  /// 'Juan 1:1-12' o 'Juan 1'.
  String get _titulo {
    final nombre = '${_libro?.name ?? ''} $_capitulo';
    return switch (_rango) {
      (final d, final h) when d == h => '$nombre:$d',
      (final d, final h) => '$nombre:$d-$h',
      null => nombre,
    };
  }

  @override
  Widget build(BuildContext context) {
    final ninos = AppStyleData.of(context).isPlayful;
    final versos = _versos;
    final libro = _libro;
    final total = _lectura?.segundos ?? 25;
    return AyudaAlEntrar(
      clave: 'leer_y_ganar',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t(
                    'bible.lectura_lampara_screen.leer_y_ganar',
                    'Leer y ganar',
                  ),
                ),
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFDF7),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: ninos
                            ? PlayfulColors.outline
                            : AppColors.goldSoft,
                        width: ninos ? 3 : 1.5,
                      ),
                    ),
                    child: versos == null || libro == null
                        ? const Center(child: CircularProgressIndicator())
                        : Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  16,
                                  18,
                                  8,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _titulo,
                                        style: TextStyle(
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
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 18),
                                  child: Text(
                                    Interfaz.t(
                                      'bible.lectura_lampara_screen.ya_leiste_toda_la_biblia_este',
                                      '¡Ya leíste toda la Biblia! Este es uno para repasar.',
                                    ),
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
                                        padding: const EdgeInsets.only(
                                          bottom: 6,
                                        ),
                                        child: Text.rich(
                                          TextSpan(
                                            children: [
                                              TextSpan(
                                                text: '${v.number} ',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.gold,
                                                ),
                                              ),
                                              TextSpan(text: v.text),
                                            ],
                                          ),
                                          style: TextStyle(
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
                    id: 'bible.lectura_lampara_screen.boton',
                    label: _faltan > 0
                        ? Interfaz.f(
                            'bible.lectura_lampara_screen.lee_faltan_s',
                            'Lee… faltan {1} s',
                            [_faltan],
                          )
                        : 'OK',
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
                  style: TextStyle(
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
