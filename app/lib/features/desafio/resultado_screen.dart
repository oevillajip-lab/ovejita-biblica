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
    if (decidio == null) return 'Empataron en todo.';
    if (decidio == 'valida') {
      return d.resultado == 'gane'
          ? 'La marca de ${d.otroNombre} no valió.'
          : 'Tu marca no valió.';
    }
    return 'Se decidió por: ${motivoDe(decidio, d.juego)}';
  }

  /// «: le quedan 5 h para jugar» según cuándo vence (no siempre 24 h).
  static String _falta(DateTime? vence) {
    if (vence == null) return '';
    final m = vence.difference(DateTime.now()).inMinutes;
    if (m <= 0) return '';
    return m < 60
        ? ': le quedan ${m.clamp(1, 59)} min para jugar'
        : ': le quedan ${(m / 60).floor()} h para jugar';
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
              d.soyRetador ? 'No aceptó' : 'Rechazado',
              d.soyRetador
                  ? '${d.otroNombre} no aceptó tu desafío.'
                  : 'Rechazaste el desafío de ${d.otroNombre}.',
              MascotMood.idle,
            ),
            'vencido' || 'anulado' => (
              'No se jugó',
              d.soyRetador
                  ? '${d.otroNombre} no jugó a tiempo.'
                  : 'No jugaste a tiempo este desafío.',
              MascotMood.idle,
            ),
            _ => (
              '¡Listo!',
              '${_mayuscula(d.miResumen)}. Ahora le toca a ${d.otroNombre}'
                  '${_falta(d.vence)}.',
              MascotMood.happy,
            ),
          }
        : switch ((d.resultado, d.abandono)) {
            (_, 'yo') => (
              'Abandonaste',
              'Saliste en medio de la partida y ganó ${d.otroNombre}.',
              MascotMood.sad,
            ),
            (_, 'otro') => (
              '¡Ganaste!',
              '${d.otroNombre} abandonó la partida.',
              MascotMood.celebrating,
            ),
            ('gane', _) => ('¡Ganaste!', _motivo(d), MascotMood.celebrating),
            ('perdi', _) => (
              'Ganó ${d.otroNombre}',
              _motivo(d),
              MascotMood.sad,
            ),
            _ => ('¡Empate!', _motivo(d), MascotMood.happy),
          };
    final premio = d.premio;
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              GameTopBar(title: 'Desafío · ${d.juego.nombre}'),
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
