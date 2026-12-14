import 'package:material_ui/material_ui.dart';

import '../../core/ui/game_dialog.dart';

import '../../core/app_scope.dart';
import '../../core/offline/copia_local.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/rewards.dart';
import '../../core/ui/scene_text.dart';
import 'missions_repository.dart';
import '../../core/errores/errores.dart';
import '../../core/app_state.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/ui/icono_juego.dart';

/// Misiones diarias: 3 por día, se renuevan a medianoche. Al cumplirlas se
/// cobran Pasos, Espigas y Talentos.
class MissionsScreen extends StatefulWidget {
  const MissionsScreen({super.key});

  @override
  State<MissionsScreen> createState() => _MissionsScreenState();
}

class _MissionsScreenState extends State<MissionsScreen> {
  MissionsRepository? _repo;
  List<DailyMission>? _missions;
  bool _error = false;

  /// Lo que se ve es la copia guardada (sin conexión).
  bool _guardada = false;
  String? _claiming;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_repo == null) {
      _repo = MissionsRepository(AppScope.of(context).client);
      _load();
    }
  }

  /// Del servidor o, sin conexión, la última copia guardada.
  Future<void> _load() async {
    setState(() => _error = false);
    final copia = await CopiaLocal.traer(
      AppScope.of(context),
      'misiones',
      _repo!.todayRows,
    );
    if (!mounted) return;
    setState(() {
      if (copia == null) {
        _error = true;
      } else {
        _missions = MissionsRepository.fromRows(copia.datos);
        _guardada = copia.guardada;
      }
    });
  }

  Future<void> _claim(DailyMission m) async {
    setState(() => _claiming = m.id);
    try {
      final data = await _repo!.claim(m.id);
      if (!mounted) return;
      if (data == null) {
        showGameToast(
          context,
          Interfaz.t(
            'missions.missions_screen.no_se_pudo_cobrar_intenta_de',
            'No se pudo cobrar. Intenta de nuevo.',
          ),
        );
      } else {
        final newLevel = AppScope.of(context).applyTotals(data);
        await _load();
        if (newLevel != null && mounted) await showLevelUp(context, newLevel);
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'missions_screen.claim');
      if (mounted) {
        showGameToast(
          context,
          Interfaz.t(
            'missions.missions_screen.no_hay_conexion_intenta_de_n',
            'No hay conexión. Intenta de nuevo.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _claiming = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final missions = _missions;
    return AyudaAlEntrar(
      clave: 'misiones',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t(
                    'missions.missions_screen.misiones_del_dia',
                    'Misiones del día',
                  ),
                  showHome: false,
                ),
                Expanded(
                  child: _error
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SinCopiaAviso(
                                  texto: Interfaz.t(
                                    'missions.missions_screen.las_misiones_se_descargan_la',
                                    'Las misiones se descargan la primera vez que entras con conexión. Vuelve cuando tengas internet.',
                                  ),
                                ),
                                const SizedBox(height: 8),
                                AppButton(
                                  id: 'missions.missions_screen.reintentar',
                                  label: Interfaz.t(
                                    'missions.missions_screen.reintentar_2',
                                    'Reintentar',
                                  ),
                                  color: PlayfulColors.green,
                                  onPressed: _load,
                                ),
                              ],
                            ),
                          ),
                        )
                      : missions == null
                      ? const Center(child: CircularProgressIndicator())
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                            children: [
                              if (_guardada) ...[
                                CopiaGuardadaAviso(),
                                const SizedBox(height: 14),
                              ],
                              SceneText(
                                Interfaz.t(
                                  'missions.missions_screen.cumple_las_misiones_y_gana_p',
                                  'Cumple las misiones y gana premios.\nSe renuevan cada día a medianoche.',
                                ),
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                              const SizedBox(height: 16),
                              if (missions.isEmpty)
                                SceneText(
                                  Interfaz.t(
                                    'missions.missions_screen.hoy_no_hay_misiones_vuelve_m',
                                    'Hoy no hay misiones. ¡Vuelve mañana!',
                                  ),
                                  fontSize: 18,
                                ),
                              for (final m in missions) ...[
                                _MissionCard(
                                  mission: m,
                                  busy: _claiming == m.id,
                                  onClaim: () => _claim(m),
                                  // Sin cumplir: lleva a donde se cumple.
                                  onIr: m.done || m.claimed
                                      ? null
                                      : () => Navigator.pop(context, m.kind),
                                ),
                                const SizedBox(height: 14),
                              ],
                            ],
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

class _MissionCard extends StatelessWidget {
  const _MissionCard({
    required this.mission,
    required this.busy,
    required this.onClaim,
    required this.onIr,
  });

  final DailyMission mission;
  final bool busy;
  final VoidCallback onClaim;

  /// Ir a cumplirla (null si ya está cumplida).
  final VoidCallback? onIr;

  Widget _icono(Color accent) => switch (mission.kind) {
    'feed' => const IconoJuego(IconoJuego.espiga, size: 32),
    'trivia_streak' => const IconoJuego(IconoJuego.racha, size: 32),
    'trivia_correct' => const IconoJuego(IconoJuego.check, size: 32),
    'play' => Icon(Icons.sports_esports_rounded, color: accent, size: 28),
    'stop' => Icon(Icons.place_rounded, color: accent, size: 28),
    'bible' => Icon(Icons.menu_book_rounded, color: accent, size: 28),
    _ => Icon(Icons.quiz_rounded, color: accent, size: 28),
  };

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final m = mission;
    final accent = m.claimed
        ? AppColors.textSecondary
        : (playful ? PlayfulColors.orange : AppColors.gold);
    return BotonServidor(
      id: 'missions.missions_screen.toque_cobrada',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onIr,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            // Fondo claro y texto oscuro.
            color: m.claimed ? const Color(0xFFF4F1EA) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: playful ? PlayfulColors.outline : AppColors.goldSoft,
              width: playful ? 3 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _icono(accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      m.title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: m.claimed
                            ? AppColors.textSecondary
                            : AppColors.textPrimary,
                        decoration: m.claimed
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                  Text(
                    '${m.progress}/${m.goal}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: m.goal == 0 ? 0 : m.progress / m.goal,
                  minHeight: 10,
                  backgroundColor: AppColors.apagado,
                  color: m.done ? PlayfulColors.green : accent,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: RewardRow(
                      steps: m.rewardSteps,
                      espigas: m.rewardEspigas,
                      talentos: m.rewardTalentos,
                      lamps: m.rewardLamps,
                    ),
                  ),
                  if (m.claimed)
                    Text(
                      Interfaz.t(
                        'missions.missions_screen.cobrada',
                        '¡Cobrada!',
                      ),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    )
                  else if (m.done)
                    SizedBox(
                      width: 120,
                      child: AppButton(
                        id: 'missions.missions_screen.recibir',
                        label: Interfaz.t(
                          'missions.missions_screen.recibir_2',
                          'Recibir',
                        ),
                        compact: true,
                        color: PlayfulColors.green,
                        busy: busy,
                        onPressed: onClaim,
                      ),
                    )
                  else if (onIr != null)
                    SizedBox(
                      width: 120,
                      child: AppButton(
                        id: 'missions.missions_screen.ir',
                        label: Interfaz.t(
                          'missions.missions_screen.ir_2',
                          'Ir',
                        ),
                        compact: true,
                        color: accent,
                        onPressed: onIr,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
