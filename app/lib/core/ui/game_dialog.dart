import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_style.dart';
import 'app_button.dart';
import '../sound/sonidos.dart';
import '../interfaz/boton_servidor.dart';
import '../interfaz/interfaz.dart';

/// Ventana con el diseño del juego (colorida para niños, blanca y dorada
/// para mayores). Devuelve true si se tocó el botón principal.
Future<bool> showGameDialog(
  BuildContext context, {
  required String title,
  required String message,
  Widget? picture,
  String? confirmLabel,
  String? cancelLabel,
  Color? confirmColor,
}) async {
  final confirmar =
      confirmLabel ?? Interfaz.t('ui.game_dialog.entendido', 'Entendido');
  unawaited(Sonidos.instance.tocar('abrir'));
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => _GameDialog(
      title: title,
      message: message,
      picture: picture,
      confirmLabel: confirmar,
      cancelLabel: cancelLabel,
      confirmColor: confirmColor,
    ),
  );
  return result == true;
}

class _GameDialog extends StatelessWidget {
  const _GameDialog({
    required this.title,
    required this.message,
    required this.picture,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.confirmColor,
  });

  final String title;
  final String message;
  final Widget? picture;
  final String confirmLabel;
  final String? cancelLabel;
  final Color? confirmColor;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
        decoration: gameCardDecoration(playful),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (picture != null) ...[
              SizedBox(height: 72, child: Center(child: picture)),
              const SizedBox(height: 10),
            ],
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: playful ? AppColors.textPrimary : AppColors.gold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                height: 1.35,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 18),
            AppButton(
              id: 'ui.game_dialog.boton',
              label: confirmLabel,
              color: confirmColor ?? PlayfulColors.green,
              onPressed: () => Navigator.of(context).pop(true),
            ),
            if (cancelLabel != null)
              BotonServidor(
                id: 'ui.game_dialog.boton_2',
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(
                    cancelLabel!,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Fondo de tarjeta del juego.
BoxDecoration gameCardDecoration(bool playful) => BoxDecoration(
  color: playful ? const Color(0xFFFFFBF0) : Colors.white,
  borderRadius: BorderRadius.circular(26),
  border: Border.all(
    color: playful ? PlayfulColors.outline : AppColors.goldSoft,
    width: playful ? 3.5 : 1.5,
  ),
  boxShadow: const [
    BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 6)),
  ],
);

/// El único aviso del juego (nada sale abajo): baja desde arriba con el
/// diseño del juego, tiene un botón claro para cerrarlo y se va solo. Puede
/// llevar un [title] y un botón (por ejemplo "Leer un capítulo").
void showGameToast(
  BuildContext context,
  String message, {
  String? title,
  Widget? icon,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 4),
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final playful = AppStyleData.of(context).isPlayful;
  _currentToast?.remove();
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _GameToast(
      message: message,
      title: title,
      icon: icon,
      playful: playful,
      actionLabel: actionLabel,
      onAction: onAction,
      duration: actionLabel == null ? duration : duration * 1.6,
      onDone: () {
        if (_currentToast == entry) _currentToast = null;
        if (entry.mounted) entry.remove();
      },
    ),
  );
  _currentToast = entry;
  overlay.insert(entry);
}

OverlayEntry? _currentToast;

class _GameToast extends StatefulWidget {
  const _GameToast({
    required this.message,
    required this.title,
    required this.icon,
    required this.playful,
    required this.actionLabel,
    required this.onAction,
    required this.duration,
    required this.onDone,
  });

  final String message;
  final String? title;
  final Widget? icon;
  final bool playful;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  final VoidCallback onDone;

  @override
  State<_GameToast> createState() => _GameToastState();
}

class _GameToastState extends State<_GameToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  )..forward();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, _close);
  }

  Future<void> _close() async {
    _timer?.cancel();
    if (!mounted) return;
    await _c.reverse();
    widget.onDone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top + 8;
    return Positioned(
      top: top,
      left: 12,
      right: 12,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, -1.4),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutBack)),
        child: Material(
          color: Colors.transparent,
          child: GestureDetector(
            onTap: _close,
            onVerticalDragEnd: (_) => _close(),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: gameCardDecoration(widget.playful),
              child: Row(
                children: [
                  if (widget.icon != null) ...[
                    SizedBox.square(dimension: 36, child: widget.icon),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.title != null)
                          Text(
                            widget.title!,
                            style: TextStyle(
                              fontSize: 16,
                              height: 1.3,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        Text(
                          widget.message,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.3,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.actionLabel != null) ...[
                    const SizedBox(width: 8),
                    BotonServidor(
                      id: 'ui.game_dialog.boton_3',
                      child: FilledButton(
                        onPressed: () {
                          _close();
                          widget.onAction?.call();
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: widget.playful
                              ? PlayfulColors.green
                              : AppColors.gold,
                          foregroundColor: Colors.white,
                          visualDensity: VisualDensity.compact,
                        ),
                        child: Text(widget.actionLabel!),
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  _BotonCerrarAviso(playful: widget.playful, onTap: _close),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// La equis para cerrar el aviso: redonda, con el borde y los colores del
/// juego, y con un toque grande para que se vea y se acierte fácil.
class _BotonCerrarAviso extends StatelessWidget {
  const _BotonCerrarAviso({required this.playful, required this.onTap});

  final bool playful;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BotonServidor(
      id: 'ui.game_dialog.cerrar_aviso',
      child: Tooltip(
        message: Interfaz.t('ui.game_dialog.cerrar_aviso', 'Cerrar'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: playful ? PlayfulColors.red : AppColors.gold,
                  border: Border.all(
                    color: playful ? PlayfulColors.outline : AppColors.goldSoft,
                    width: playful ? 2.5 : 1.5,
                  ),
                ),
                child: const Icon(
                  Icons.close_rounded,
                  size: 22,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Etiqueta "usa 1 Lámpara" (o similar) en forma de píldora.
class GamePill extends StatelessWidget {
  const GamePill({
    super.key,
    required this.text,
    this.trailing,
    this.letra = 15,
  });

  final String text;
  final Widget? trailing;

  /// Tamaño de la letra (el relleno se achica con ella).
  final double letra;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: letra * 0.9,
        vertical: letra * 0.4,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 2 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: TextStyle(
              fontSize: letra,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          if (trailing != null) ...[SizedBox(width: letra * 0.4), trailing!],
        ],
      ),
    );
  }
}
