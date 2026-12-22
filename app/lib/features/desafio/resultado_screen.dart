import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/sound/sonidos.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/rewards.dart';
import '../../core/ui/scene_text.dart';
import '../mascot/mascot_avatar.dart';
import 'boton_revancha.dart';
import 'desafio_repository.dart';
import 'widgets/tarjetas_ruleta.dart';
import 'elegir_amigo_screen.dart';
import 'insignia.dart';
import 'liga.dart';
import 'marcador_tarjeta.dart';
import 'perla.dart';
import '../../core/errores/errores.dart';
import '../../core/app_state.dart';
import '../../core/interfaz/interfaz.dart';

/// Cómo terminó mi parte de un desafío. Si el otro todavía no jugó, avisa
/// que le toca; si terminó, muestra quién ganó, cobra el premio y la barra
/// de la liga.
class ResultadoScreen extends StatefulWidget {
  const ResultadoScreen({super.key, required this.desafio});

  final Desafio desafio;

  @override
  State<ResultadoScreen> createState() => _ResultadoScreenState();
}

class _ResultadoScreenState extends State<ResultadoScreen> {
  bool _listo = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_listo) {
      _listo = true;
      unawaited(_alEntrar());
    }
  }

  Future<void> _alEntrar() async {
    final d = widget.desafio;
    final app = AppScope.of(context);
    if (!d.terminado) {
      unawaited(Sonidos.instance.tocar('ganar'));
      return;
    }
    unawaited(
      Sonidos.instance.tocar(switch (d.resultado) {
        'gane' => 'perfecto',
        'perdi' => 'perder',
        _ => 'ganar',
      }),
    );
    // Ganó una perla (y todavía no la cobró): la concha y la perla.
    if (d.premioDe('perla') > 0 && !d.cobrado) {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;
      await mostrarPerlaGanada(context);
      if (!mounted) return;
    }
    if (_subio(d)) {
      await Future<void>.delayed(const Duration(milliseconds: 600));
      unawaited(Sonidos.instance.tocar('nivel'));
    }
    if (d.cobrado) return;
    try {
      final r = await DesafioRepository(app.client).cobrar(d.id);
      if (r != null && mounted) {
        final nivel = app.applyTotals(r);
        if (nivel != null) await showLevelUp(context, nivel);
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'resultado_screen.alEntrar');
      if (mounted) {
        showGameToast(
          context,
          Interfaz.t(
            'desafio.resultado_screen.tu_premio_llega_cuando_vuelv',
            'Tu premio llega cuando vuelva la conexión.',
          ),
        );
      }
    }
  }

  static String _mayuscula(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  /// Por qué terminó así, en una línea: «Se decidió por: menos piedras».
  static String _motivo(Desafio d) {
    final decidio = d.marcadorFinal?.decidio;
    if (decidio == null) {
      return Interfaz.t(
        'desafio.resultado_screen.empataron_en_todo',
        'Empataron en todo.',
      );
    }
    if (decidio == 'valida') {
      return d.resultado == 'gane'
          ? Interfaz.f(
              'desafio.resultado_screen.la_marca_de_no_valio',
              'La marca de {1} no valió.',
              [d.otroNombre],
            )
          : Interfaz.t(
              'desafio.resultado_screen.tu_marca_no_valio',
              'Tu marca no valió.',
            );
    }
    return Interfaz.f(
      'desafio.resultado_screen.se_decidio_por',
      'Se decidió por: {1}',
      [motivoDe(decidio, d.juego)],
    );
  }

  /// «: le quedan 5 h para jugar» según cuándo vence (no siempre 24 h).
  static String _falta(DateTime? vence) {
    if (vence == null) return '';
    final m = vence.difference(DateTime.now()).inMinutes;
    if (m <= 0) return '';
    return m < 60
        ? Interfaz.f(
            'desafio.resultado_screen.le_quedan_min_para_jugar',
            ': le quedan {1} min para jugar',
            [m.clamp(1, 59)],
          )
        : Interfaz.f(
            'desafio.resultado_screen.le_quedan_h_para_jugar',
            ': le quedan {1} h para jugar',
            [(m / 60).floor()],
          );
  }

  /// Con la perla de esta partida subió de división.
  static bool _subio(Desafio d) =>
      d.premioDe('perla') > 0 &&
      Liga.dePerlas(d.perlas).paso > Liga.dePerlas(d.perlas - 1).paso;

  @override
  Widget build(BuildContext context) {
    final d = widget.desafio;
    final characterId = AppScope.of(context).mascot?.characterId ?? 'ovejita';
    final e = EstiloDesafio.de(context);
    final (String titulo, String detalle, MascotMood cara) = !d.terminado
        ? switch (d.estado) {
            'rechazado' => (
              d.soyRetador
                  ? Interfaz.t(
                      'desafio.resultado_screen.no_acepto',
                      'No aceptó',
                    )
                  : Interfaz.t(
                      'desafio.resultado_screen.rechazado',
                      'Rechazado',
                    ),
              d.soyRetador
                  ? Interfaz.f(
                      'desafio.resultado_screen.no_acepto_tu_desafio',
                      '{1} no aceptó tu desafío.',
                      [d.otroNombre],
                    )
                  : Interfaz.f(
                      'desafio.resultado_screen.rechazaste_el_desafio_de',
                      'Rechazaste el desafío de {1}.',
                      [d.otroNombre],
                    ),
              MascotMood.idle,
            ),
            'vencido' || 'anulado' => (
              Interfaz.t('desafio.resultado_screen.no_se_jugo', 'No se jugó'),
              d.soyRetador
                  ? Interfaz.f(
                      'desafio.resultado_screen.no_jugo_a_tiempo',
                      '{1} no jugó a tiempo.',
                      [d.otroNombre],
                    )
                  : Interfaz.t(
                      'desafio.resultado_screen.no_jugaste_a_tiempo_este_desafio',
                      'No jugaste a tiempo este desafío.',
                    ),
              MascotMood.idle,
            ),
            _ => (
              Interfaz.t('desafio.resultado_screen.listo', '¡Listo!'),
              Interfaz.f(
                'desafio.resultado_screen.ahora_le_toca_a',
                '{1}. Ahora le toca a {2}{3}.',
                [_mayuscula(d.miResumen), d.otroNombre, _falta(d.vence)],
              ),
              MascotMood.happy,
            ),
          }
        : switch ((d.resultado, d.abandono)) {
            (_, 'yo') => (
              Interfaz.t('desafio.resultado_screen.abandonaste', 'Abandonaste'),
              Interfaz.f(
                'desafio.resultado_screen.saliste_en_medio_de_la_partida',
                'Saliste en medio de la partida y ganó {1}.',
                [d.otroNombre],
              ),
              MascotMood.sad,
            ),
            (_, 'otro') => (
              Interfaz.t('desafio.resultado_screen.ganaste', '¡Ganaste!'),
              Interfaz.f(
                'desafio.resultado_screen.abandono_la_partida',
                '{1} abandonó la partida.',
                [d.otroNombre],
              ),
              MascotMood.celebrating,
            ),
            ('gane', _) => (
              Interfaz.t('desafio.resultado_screen.ganaste_2', '¡Ganaste!'),
              _motivo(d),
              MascotMood.celebrating,
            ),
            ('perdi', _) => (
              Interfaz.f('desafio.resultado_screen.gano', 'Ganó {1}', [
                d.otroNombre,
              ]),
              _motivo(d),
              MascotMood.sad,
            ),
            _ => (
              Interfaz.t('desafio.resultado_screen.empate', '¡Empate!'),
              _motivo(d),
              MascotMood.happy,
            ),
          };
    final premio = d.premio;
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              GameTopBar(
                title: Interfaz.f(
                  'desafio.resultado_screen.desafio',
                  'Desafío · {1}',
                  [d.juego.nombre],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                  children: [
                    Center(
                      child: MascotAvatar(
                        characterId: characterId,
                        mood: cara,
                        size: 150,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SceneText(titulo, fontSize: 30),
                    ),
                    const SizedBox(height: 6),
                    SceneText(
                      detalle,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                    if (d.misTarjetas case final mias?) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          children: [
                            TarjetasRuleta(
                              nombre: Interfaz.t(
                                'desafio.resultado_screen.tu',
                                'Tú',
                              ),
                              ganadas: mias,
                            ),
                            const SizedBox(height: 8),
                            TarjetasRuleta(
                              nombre: d.otroNombre,
                              ganadas: d.susTarjetas ?? const {},
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (d.marcadorFinal case final m?
                        when m.filas.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      MarcadorTarjeta(marcador: m, otroNombre: d.otroNombre),
                    ],
                    if (d.terminado && premio != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: e.tarjeta(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              Interfaz.t(
                                'desafio.resultado_screen.tu_premio',
                                'Tu premio',
                              ),
                              style: e.nombre,
                            ),
                            const SizedBox(height: 6),
                            RewardRow(
                              espigas: d.premioDe('espigas'),
                              talentos: d.premioDe('talentos'),
                              lamps: d.premioDe('lamparas'),
                            ),
                            if (d.premioDe('perla') > 0) ...[
                              const SizedBox(height: 6),
                              PerlaCuenta(
                                d.premioDe('perla'),
                                size: 28,
                                color: e.texto,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    if (d.terminado) ...[
                      const SizedBox(height: 14),
                      BarraLiga(perlas: d.perlas, subio: _subio(d)),
                    ],
                    // Revancha: solo si el servidor dice que todavía la
                    // puedo pedir (soy el desafiado, no se usó, no venció).
                    if (d.terminado &&
                        d.otro != null &&
                        d.revanchaHasta != null &&
                        d.revanchaHasta!.isAfter(DateTime.now())) ...[
                      const SizedBox(height: 16),
                      BotonServidor(
                        id: 'desafio.resultado_screen.revancha',
                        child: BotonRevancha(
                          hasta: d.revanchaHasta,
                          onTap: () => unawaited(
                            pedirRevancha(context, d.otro!, d.juego),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    AppButton(
                      id: 'desafio.resultado_screen.volver',
                      label: Interfaz.t(
                        'desafio.resultado_screen.volver_2',
                        'Volver',
                      ),
                      color: PlayfulColors.green,
                      onPressed: () => Navigator.of(context).pop(),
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
