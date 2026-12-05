import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/offline/copia_local.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import 'desafios_panel.dart';
import 'desafio_repository.dart';
import 'te_toca.dart';
import 'elegir_amigo_screen.dart';
import 'estado_perlas.dart';
import 'insignia.dart';
import 'liga.dart';
import 'perla.dart';
import 'ranking_screen.dart';
import '../rebano/rebano_screen.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';

/// Modo Desafíos: mi liga y mi división, desafiar a un amigo o a un rival al
/// azar, el ranking y todos mis desafíos (los que me tocan y los
/// resultados). Solo los desafíos suben en la liga; jugar solo no cuenta.
class DesafiosScreen extends StatefulWidget {
  const DesafiosScreen({super.key, this.abrir});

  /// Desafío a abrir al entrar (desde su notificación).
  final int? abrir;

  @override
  State<DesafiosScreen> createState() => _DesafiosScreenState();
}

class _DesafiosScreenState extends State<DesafiosScreen> {
  final _panel = GlobalKey<DesafiosPanelState>();

  /// Desafíos en los que me toca jugar: van arriba de todo.
  List<Desafio> _pendientes = const [];

  /// Mis perlas en esta liga (null: sin conexión y sin copia guardada).
  int? _perlas;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_cargando == null) {
      unawaited(_cargarPerlas());
      // La primera vez: las perlas solo se ganan aquí y son valiosas.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(avisoPerlasPrimeraVez(context));
      });
    }
  }

  Future<void>? _cargando;

  Future<void> _cargarPerlas() => _cargando =
      CopiaLocal.traer(
        AppScope.of(context),
        'mis_perlas',
        () => misPerlas(context),
      ).then((copia) {
        if (!mounted || copia == null) return;
        setState(() => _perlas = (copia.datos as num?)?.toInt() ?? 0);
      });

  Future<void> _recargar() async {
    await _cargarPerlas();
    await _panel.currentState?.recargar();
  }

  Future<void> _amigo() async {
    final juego = await elegirJuego(context);
    if (juego == null || !mounted) return;
    await Navigator.of(
      context,
    ).push(RutaServidor<void>(builder: (_) => ElegirAmigoScreen(juego: juego)));
    if (mounted) await _recargar();
  }

  Future<void> _azar() async {
    final juego = await elegirJuego(
      context,
      titulo: Interfaz.t(
        'desafio.desafios_screen.a_que_juego_quieres_desafiar',
        '¿A qué juego quieres desafiar?',
      ),
    );
    if (juego == null || !mounted) return;
    await desafiarAzar(context, juego);
    if (mounted) await _recargar();
  }

  Future<void> _rebano() async {
    await Navigator.of(context)
        .push(RutaServidor<void>(builder: (_) => const RebanoScreen()));
    if (mounted) await _recargar();
  }

  Future<void> _ranking() =>
      Navigator.of(context)
          .push(RutaServidor<void>(builder: (_) => const RankingScreen()));

  @override
  Widget build(BuildContext context) {
    final grupo = GrupoLiga.de(AppScope.of(context).ageGroup);
    final perlas = _perlas;
    return AyudaAlEntrar(
      clave: 'desafios',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t(
                    'desafio.desafios_screen.desafios',
                    'Desafíos',
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _recargar,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                      // Cada sección con su nombre: el servidor puede
                      // cambiarles el orden u ocultarlas
                      // (interfaz.json → pantallas.DesafiosScreen).
                      children: seccionesServidor(
                        'DesafiosScreen',
                        [
                          // Lo primero: si me desafiaron o me piden revancha.
                          (
                            'te_toca',
                            [
                              for (final d in _pendientes.take(3))
                                TeToca(
                                  desafio: d,
                                  onJugar: () =>
                                      unawaited(_panel.currentState?.jugar(d)),
                                ),
                            ],
                          ),
                          ('perlas', [const EstadoPerlas()]),
                          (
                            'liga',
                            [
                              CabeceraLiga(grupo: grupo, perlas: perlas),
                              const SizedBox(height: 12),
                              if (perlas != null) ...[
                                BarraLiga(perlas: perlas),
                                const SizedBox(height: 16),
                              ],
                            ],
                          ),
                          (
                            'desafiar_amigo',
                            [
                              AppButton(
                                id: 'desafio.desafios_screen.desafiar_a_un_amigo',
                                label: Interfaz.t(
                                  'desafio.desafios_screen.desafiar_a_un_amigo_2',
                                  'Desafiar a un amigo',
                                ),
                                color: PlayfulColors.blue,
                                onPressed: _amigo,
                              ),
                              const SizedBox(height: 12),
                            ],
                          ),
                          (
                            'azar',
                            [
                              AppButton(
                                id: 'desafio.desafios_screen.rival_al_azar',
                                label: Interfaz.t(
                                  'desafio.desafios_screen.rival_al_azar_2',
                                  'Rival al azar',
                                ),
                                color: PlayfulColors.purple,
                                onPressed: _azar,
                              ),
                              const SizedBox(height: 12),
                            ],
                          ),
                          (
                            'ranking',
                            [
                              AppButton(
                                id: 'desafio.desafios_screen.ranking',
                                label: Interfaz.t(
                                  'desafio.desafios_screen.ranking_2',
                                  'Ranking',
                                ),
                                color: PlayfulColors.yellow,
                                onPressed: _ranking,
                              ),
                              const SizedBox(height: 12),
                            ],
                          ),
                          (
                            'rebano',
                            [
                              AppButton(
                                id: 'desafio.desafios_screen.mi_rebano',
                                label: Interfaz.t(
                                  'desafio.desafios_screen.mi_rebano_2',
                                  'Mi rebaño',
                                ),
                                color: PlayfulColors.green,
                                onPressed: _rebano,
                              ),
                              const SizedBox(height: 12),
                            ],
                          ),
                          (
                            'mis_desafios',
                            [
                              DesafiosPanel(
                                key: _panel,
                                abrir: widget.abrir,
                                onPendientes: (l) {
                                  if (mounted) setState(() => _pendientes = l);
                                },
                              ),
                            ],
                          ),
                        ],
                        botones: const {
                          'desafiar_amigo',
                          'azar',
                          'ranking',
                          'rebano',
                        },
                      ),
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

/// Emblema de mi liga (ya trae el nombre escrito), mis perlas si se
/// saben y el recordatorio de que las perlas solo se ganan en desafíos.
class CabeceraLiga extends StatelessWidget {
  const CabeceraLiga({super.key, required this.grupo, this.perlas});

  final GrupoLiga grupo;

  /// Mis perlas (null: no se muestran).
  final int? perlas;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final mias = perlas;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: e.tarjeta(),
      child: Row(
        children: [
          SizedBox(
            width: 112,
            height: 112,
            child: GameImage(grupo.emblema, semanticLabel: grupo.nombre),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (mias != null) PerlaCuenta(mias, size: 40, color: e.texto),
                const SizedBox(height: 6),
                Text(
                  Interfaz.t(
                    'desafio.desafios_screen.las_perlas_solo_se_ganan_en',
                    'Las perlas solo se ganan en desafíos',
                  ),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: e.texto,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
