import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_style.dart';
import '../sound/sonidos.dart';

/// Botón principal de la app. En el estilo colorido es grueso, de color, con
/// contorno oscuro y sombra abajo (como un botón de juego). En el
/// minimalista es blanco con borde dorado fino.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = PlayfulColors.yellow,
    this.icon,
    this.busy = false,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;

  /// Color en el estilo colorido.
  final Color color;
  final Widget? icon;
  final bool busy;

  /// Más chico (para acciones secundarias).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final content = busy
        ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[icon!, const SizedBox(width: 10)],
              // Siempre en una línea: si no entra, la letra se achica un poco
              // en vez de cortar la palabra en dos renglones.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          );

    final tocar = busy || onPressed == null
        ? null
        : () {
            unawaited(Sonidos.instance.tocar('toque'));
            onPressed!();
          };
    if (!AppStyleData.of(context).isPlayful) {
      return OutlinedButton(onPressed: tocar, child: content);
    }
    return _ChunkyButton(
      color: color,
      onPressed: tocar,
      compact: compact,
      child: content,
    );
  }
}

class _ChunkyButton extends StatefulWidget {
  const _ChunkyButton({
    required this.color,
    required this.onPressed,
    required this.child,
    required this.compact,
  });

  final Color color;
  final VoidCallback? onPressed;
  final Widget child;
  final bool compact;

  @override
  State<_ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<_ChunkyButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final base = enabled ? widget.color : AppColors.goldSoft;
    final shadow = Color.lerp(base, Colors.black, 0.28)!;
    final depth = widget.compact ? 4.0 : 6.0;
    final offset = _pressed ? depth : 0.0;

    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
      onTapUp: enabled
          ? (_) {
              setState(() => _pressed = false);
              widget.onPressed!();
            }
          : null,
      child: Padding(
        padding: EdgeInsets.only(top: offset, bottom: depth - offset),
        child: Container(
          constraints: BoxConstraints(minHeight: widget.compact ? 48 : 66),
          padding: EdgeInsets.symmetric(
            horizontal: 20,
            vertical: widget.compact ? 8 : 12,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(widget.compact ? 18 : 24),
            border: Border.all(color: PlayfulColors.outline, width: 3),
            boxShadow: [
              if (!_pressed)
                BoxShadow(
                  color: shadow,
                  offset: Offset(0, depth),
                  blurRadius: 0,
                  spreadRadius: -1,
                ),
            ],
          ),
          child: DefaultTextStyle.merge(
            style: TextStyle(
              color: Colors.white,
              fontSize: widget.compact ? 18 : 24,
              fontWeight: FontWeight.w700,
              shadows: const [
                Shadow(color: PlayfulColors.outline, offset: Offset(0, 2)),
                Shadow(color: PlayfulColors.outline, offset: Offset(1.5, 0)),
                Shadow(color: PlayfulColors.outline, offset: Offset(-1.5, 0)),
                Shadow(color: PlayfulColors.outline, offset: Offset(0, -1.5)),
              ],
            ),
            child: IconTheme.merge(
              data: const IconThemeData(color: Colors.white),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
