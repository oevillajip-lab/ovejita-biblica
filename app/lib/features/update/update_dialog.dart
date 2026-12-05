import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_button.dart';
import '../../core/update/update_service.dart';
import '../mascot/mascot_avatar.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Muestra el cartel "Nueva versión". Si es obligatoria no se puede cerrar.
Future<void> showUpdateDialog(BuildContext context, AppRelease release) {
  return showDialog<void>(
    context: context,
    barrierDismissible: !release.required,
    builder: (_) => PopScope(
      canPop: !release.required,
      child: UpdateDialog(release: release),
    ),
  );
}

/// Cartel de actualización con el diseño del juego. Al tocar Actualizar se
/// descarga: el logo se llena de color como un líquido y la ovejita baila.
class UpdateDialog extends StatefulWidget {
  const UpdateDialog({super.key, required this.release});

  final AppRelease release;

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  UpdateService? _service;
  double? _progress; // null = todavía no empezó
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _service ??= UpdateService(AppScope.of(context).client);
  }

  Future<void> _update() async {
    setState(() {
      _progress = 0;
      _error = null;
    });
    try {
      await _service!.downloadAndInstall(widget.release, (p) {
        if (mounted) setState(() => _progress = p);
      });
    } on UpdateFailed catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _progress = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final app = AppScope.of(context);
    final characterId = app.mascot?.characterId ?? 'ovejita';
    final downloading = _progress != null;
    final r = widget.release;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        decoration: BoxDecoration(
          color: playful ? const Color(0xFFFFFBF0) : Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: playful ? PlayfulColors.outline : AppColors.goldSoft,
            width: playful ? 4 : 1.5,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                downloading
                    ? 'Actualizando…'
                    : Interfaz.t(
                        'update.update_dialog.nueva_version',
                        '¡Nueva versión!',
                      ),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: playful ? AppColors.textPrimary : AppColors.gold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                Interfaz.f('update.update_dialog.version', 'Versión {1}', [
                  r.version,
                ]),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              if (downloading) ...[
                LiquidLogo(progress: _progress!, size: 170),
                const SizedBox(height: 6),
                Text(
                  '${(_progress! * 100).round()} %',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                DancingSheep(characterId: characterId, size: 120),
                Text(
                  Interfaz.t(
                    'update.update_dialog.no_cierres_el_juego_mientras',
                    'No cierres el juego mientras se descarga.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ] else ...[
                MascotAvatar(
                  characterId: characterId,
                  mood: MascotMood.greeting,
                  size: 140,
                ),
                if (r.notes.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: playful
                          ? const Color(0xFFFFF1CC)
                          : const Color(0xFFFAF6EC),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          Interfaz.t(
                            'update.update_dialog.novedades',
                            'Novedades',
                          ),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          r.notes.trim(),
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.35,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFC62828),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                AppButton(
                  id: 'update.update_dialog.boton',
                  label: _error == null
                      ? Interfaz.t(
                          'update.update_dialog.actualizar',
                          'Actualizar',
                        )
                      : Interfaz.t(
                          'update.update_dialog.intentar_de_nuevo',
                          'Intentar de nuevo',
                        ),
                  color: PlayfulColors.green,
                  icon: const Icon(Icons.download_rounded),
                  onPressed: _update,
                ),
                if (!r.required) ...[
                  const SizedBox(height: 8),
                  BotonServidor(
                    id: 'update.update_dialog.mas_tarde',
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        Interfaz.t(
                          'update.update_dialog.mas_tarde_2',
                          'Más tarde',
                        ),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ] else
                  Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      Interfaz.t(
                        'update.update_dialog.esta_actualizacion_es_necesa',
                        'Esta actualización es necesaria para seguir jugando.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Logo de Ovi en gris que se llena de color desde abajo, con una ola de
/// líquido en la superficie, según [progress] (0 a 1).
class LiquidLogo extends StatefulWidget {
  const LiquidLogo({super.key, required this.progress, this.size = 160});

  final double progress;
  final double size;

  @override
  State<LiquidLogo> createState() => _LiquidLogoState();
}

class _LiquidLogoState extends State<LiquidLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  static const _logo = AssetImage('assets/branding/logo.png');

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final logo = Image(image: _logo, width: s, height: s, fit: BoxFit.contain);
    return SizedBox.square(
      dimension: s,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: widget.progress.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 250),
        builder: (context, level, _) => AnimatedBuilder(
          animation: _wave,
          builder: (context, _) => Stack(
            children: [
              // Logo apagado (gris y más claro).
              Opacity(
                opacity: 0.55,
                child: ColorFiltered(
                  colorFilter: const ColorFilter.matrix([
                    0.33, 0.33, 0.33, 0, 0, //
                    0.33, 0.33, 0.33, 0, 0,
                    0.33, 0.33, 0.33, 0, 0,
                    0, 0, 0, 1, 0,
                  ]),
                  child: logo,
                ),
              ),
              // Logo a color, recortado por el nivel del líquido.
              ClipPath(
                clipper: _WaveClipper(level: level, phase: _wave.value),
                child: logo,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WaveClipper extends CustomClipper<Path> {
  _WaveClipper({required this.level, required this.phase});

  final double level;
  final double phase;

  @override
  Path getClip(Size size) {
    if (level >= 0.999) return Path()..addRect(Offset.zero & size);
    final y = size.height * (1 - level);
    final amp = level <= 0.001 ? 0.0 : size.height * 0.035;
    final path = Path()..moveTo(0, y);
    for (var x = 0.0; x <= size.width; x += 4) {
      path.lineTo(
        x,
        y + math.sin((x / size.width * 2 + phase * 2) * math.pi) * amp,
      );
    }
    path
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(_WaveClipper old) =>
      old.level != level || old.phase != phase;
}

/// La ovejita bailando: se balancea de lado a lado y salta al ritmo.
class DancingSheep extends StatefulWidget {
  const DancingSheep({super.key, required this.characterId, this.size = 120});

  final String characterId;
  final double size;

  @override
  State<DancingSheep> createState() => _DancingSheepState();
}

class _DancingSheepState extends State<DancingSheep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beat = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sheep = MascotAvatar(
      characterId: widget.characterId,
      mood: MascotMood.celebrating,
      size: widget.size,
    );
    return AnimatedBuilder(
      animation: _beat,
      builder: (context, child) {
        final t = _beat.value * 2 * math.pi;
        return Transform.translate(
          offset: Offset(math.sin(t) * 10, -math.sin(t * 2).abs() * 12),
          child: Transform.rotate(angle: math.sin(t) * 0.12, child: child),
        );
      },
      child: sheep,
    );
  }
}
