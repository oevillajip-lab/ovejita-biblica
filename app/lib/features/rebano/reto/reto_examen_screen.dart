import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/app_scope.dart';
import '../../../core/errores/errores.dart';
import '../../../core/theme/app_style.dart';
import '../../../core/ui/app_background.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/game_dialog.dart';
import '../../../core/ui/nav_buttons.dart';
import '../../desafio/insignia.dart';
import 'reto_datos.dart';
import '../../../core/interfaz/interfaz.dart';

/// Examen final del reto: una pregunta por vez, con su tiempo (el que mide
/// el servidor). Un solo intento.
class RetoExamenScreen extends StatefulWidget {
  const RetoExamenScreen({super.key, required this.retoId});

  final int retoId;

  @override
  State<RetoExamenScreen> createState() => _RetoExamenScreenState();
}

class _RetoExamenScreenState extends State<RetoExamenScreen> {
  Map<String, dynamic>? _pregunta;
  int? _elegida;
  int? _correcta;
  int _aciertos = 0;
  int _semillas = 0;
  double _restante = 0;
  Timer? _reloj;
  bool _respondiendo = false;

  RetoRepositorio get _repo => RetoRepositorio(AppScope.of(context).client);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _siguiente());
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  Future<void> _siguiente() async {
    Map<String, dynamic> p;
    try {
      p = await _repo.pregunta(widget.retoId);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'reto_examen.pregunta');
      if (mounted) Navigator.of(context).pop();
      return;
    }
    if (!mounted) return;
    if (p['ok'] != true) {
      await _fin();
      return;
    }
    setState(() {
      _pregunta = p;
      _elegida = null;
      _correcta = null;
      _restante = (p['restante'] as num?)?.toDouble() ?? 10;
    });
    _reloj?.cancel();
    _reloj = Timer.periodic(const Duration(milliseconds: 200), (t) {
      if (!mounted) return;
      setState(() => _restante = (_restante - 0.2).clamp(0, 999));
      if (_restante <= 0) {
        t.cancel();
        unawaited(_responder(-1));
      }
    });
  }

  Future<void> _responder(int opcion) async {
    final p = _pregunta;
    if (p == null || _respondiendo || _correcta != null) return;
    _reloj?.cancel();
    setState(() {
      _respondiendo = true;
      _elegida = opcion;
    });
    Map<String, dynamic> r;
    try {
      r = await _repo.responder(
        widget.retoId,
        (p['idx'] as num).toInt(),
        opcion,
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'reto_examen.responder');
      r = const {};
    }
    if (!mounted) return;
    setState(() {
      _respondiendo = false;
      _correcta = (r['correct_index'] as num?)?.toInt() ?? -1;
      if (r['correcta'] == true) _aciertos++;
      _semillas += (r['semillas'] as num?)?.toInt() ?? 0;
    });
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    if (r['fin'] == true) {
      await _fin();
    } else {
      await _siguiente();
    }
  }

  Future<void> _fin() async {
    _reloj?.cancel();
    await showGameDialog(
      context,
      title: Interfaz.t(
        'reto.reto_examen_screen.terminaste_el_examen',
        '¡Terminaste el examen!',
      ),
      message: Interfaz.f(
        'reto.reto_examen_screen.acertaste_ganaste_semillas_para_tu_rebano',
        'Acertaste {1}. Ganaste {2} semillas para tu rebaño.',
        [_aciertos, _semillas],
      ),
      confirmLabel: Interfaz.t('reto.reto_examen_screen.genial', '¡Genial!'),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final p = _pregunta;
    final opciones = [
      for (final o in (p?['opciones'] as List? ?? const [])) '$o',
    ];
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              GameTopBar(
                title: p == null
                    ? Interfaz.t(
                        'reto.reto_examen_screen.examen_final',
                        'Examen final',
                      )
                    : Interfaz.f(
                        'reto.reto_examen_screen.pregunta_de',
                        'Pregunta {1} de {2}',
                        [p['numero'], p['maximo']],
                      ),
              ),
              Expanded(
                child: p == null
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          LinearProgressIndicator(
                            value:
                                (_restante /
                                        ((p['segundos'] as num?)?.toDouble() ??
                                            10))
                                    .clamp(0, 1),
                            minHeight: 8,
                            color: e.acento,
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: e.tarjeta(),
                            child: Text(
                              '${p['pregunta']}',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: e.texto,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          for (var i = 0; i < opciones.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: AppButton(
                                id: 'reto.reto_examen_screen.boton',
                                label: opciones[i],
                                color: _correcta == null
                                    ? (_elegida == i
                                          ? PlayfulColors.yellow
                                          : Colors.white)
                                    : (i == _correcta
                                          ? PlayfulColors.green
                                          : (i == _elegida
                                                ? PlayfulColors.red
                                                : Colors.white)),
                                onPressed: _correcta != null || _respondiendo
                                    ? null
                                    : () => _responder(i),
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
