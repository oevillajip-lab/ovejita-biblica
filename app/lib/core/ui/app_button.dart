import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'diseno.dart';
import 'texto_que_se_desliza.dart';
import '../theme/app_style.dart';
import '../sound/sonidos.dart';
import '../interfaz/boton_servidor.dart';
import '../interfaz/interfaz.dart';

/// Botón principal de la app. En el estilo colorido es grueso, de color, con
/// contorno oscuro y sombra abajo (como un botón de juego). En el
/// minimalista es blanco con borde dorado fino.
/// Desde cuántas letras una respuesta pasa a varios renglones.
const _largoDeUnaLinea = 34;

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = PlayfulColors.yellow,
    this.icon,
    this.busy = false,
    this.compact = false,
    this.aLaIzquierda = false,
    this.id,
  });

  /// Nombre del botón para el servidor (interfaz.json → botones): se puede
  /// ocultar, apagar, cambiarle el texto o llevarlo a otro lugar.
  final String? id;

  final String label;
  final VoidCallback? onPressed;

  /// Color en el estilo colorido.
  final Color color;
  final Widget? icon;
  final bool busy;

  /// Más chico (para acciones secundarias).
  final bool compact;

  /// El contenido arranca a la izquierda en vez de ir centrado.
  ///
  /// Para listas de opciones: todas las respuestas empiezan en la misma
  /// columna y se leen de un vistazo.
  final bool aLaIzquierda;

  /// El texto que se ve (el del servidor si lo cambió).
  String get textoVisible => Interfaz.boton(id)?.texto ?? label;

  /// El mismo botón, en tamaño chico (para las grillas).
  AppButton compacto() => AppButton(
    key: key,
    id: id,
    label: label,
    onPressed: onPressed,
    color: color,
    icon: icon,
    busy: busy,
    compact: true,
  );

  @override
  Widget build(BuildContext context) {
    final servidor = Interfaz.boton(id);
    final label = servidor?.texto ?? this.label;
    final content = busy
        ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          )
        : Row(
            // Alineado a la izquierda, el texto arranca siempre en el mismo
            // lugar: una lista de respuestas se lee de un vistazo en vez de
            // quedar cada una corrida según su largo.
            mainAxisSize: aLaIzquierda ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (icon != null) ...[icon!, const SizedBox(width: 10)],
              // Siempre en una línea: si no entra, la letra se achica un poco
              // en vez de cortar la palabra en dos renglones.
              // Con [TamanoComun] arriba (una grilla de botones), todos usan
              // el mismo tamaño de letra.
              Flexible(
                child: Builder(
                  builder: (context) =>
                      // Una respuesta larga (un versículo, una frase) no se
                      // achica hasta no leerse: se ve completa dentro de su
                      // botón y, si aún no entra, baja sola.
                      aLaIzquierda && label.length > _largoDeUnaLinea
                      ? TextoQueSeDesliza(
                          label,
                          estilo: DefaultTextStyle.of(context).style,
                          alturaMaxima: 110,
                        )
                      : TextoUnaLinea(
                          label,
                          estilo: DefaultTextStyle.of(context).style,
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
    final Widget boton = !AppStyleData.of(context).isPlayful
        ? _BotonOro(onPressed: tocar, compact: compact, child: content)
        : _ChunkyButton(
            color: color,
            onPressed: tocar,
            compact: compact,
            child: content,
          );
    final idServidor = id;
    return idServidor == null
        ? boton
        : BotonServidor(id: idServidor, child: boton);
  }
}

/// Botón del estilo normal: blanco con borde de oro pulido (con brillo).
class _BotonOro extends StatelessWidget {
  const _BotonOro({
    required this.onPressed,
    required this.child,
    required this.compact,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final radio = BorderRadius.circular(16);
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: double.infinity,
          minHeight: compact ? 44 : 48,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: AppColors.oroPulido,
            borderRadius: radio,
          ),
          child: Padding(
            padding: const EdgeInsets.all(1.8),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14.2),
              child: InkWell(
                borderRadius: BorderRadius.circular(14.2),
                onTap: onPressed,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: compact ? 40.4 : 44.4),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: IconTheme.merge(
                        data: IconThemeData(color: AppColors.gold),
                        child: DefaultTextStyle.merge(
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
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
    final base = enabled ? widget.color : AppColors.apagado;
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
