import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../sound/voz.dart';
import '../theme/app_colors.dart';
import '../theme/app_style.dart';
import '../interfaz/boton_servidor.dart';
import '../interfaz/interfaz.dart';

/// Parlante: la ovejita lee [texto] en voz alta. Al aparecer late un par de
/// veces para que se vea que se puede tocar. Mientras lee, se vuelve
/// «parar». Si el texto cambia o el botón desaparece (se eligió una
/// opción, se pasó al siguiente), se calla.
class BotonLeer extends StatefulWidget {
  const BotonLeer({
    super.key,
    required this.texto,
    this.tamano = 26,
    this.alTerminar,
  });

  final String texto;
  final double tamano;

  /// Se llama cuando el texto se escuchó entero (no si se cortó a la mitad).
  final VoidCallback? alTerminar;

  @override
  State<BotonLeer> createState() => _BotonLeerState();
}

class _BotonLeerState extends State<BotonLeer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _latido = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    unawaited(_latir());
  }

  /// Tres latidos al aparecer (no todo el tiempo: molestaría).
  Future<void> _latir() async {
    for (var i = 0; i < 3 && mounted; i++) {
      await _latido.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(BotonLeer old) {
    super.didUpdateWidget(old);
    if (old.texto != widget.texto) {
      Voz.instancia.callarSiEs(this);
      unawaited(_latir());
    }
  }

  @override
  void dispose() {
    Voz.instancia.callarSiEs(this);
    _latido.dispose();
    super.dispose();
  }

  void _tocar() {
    final voz = Voz.instancia;
    if (voz.hablando.value == this) {
      unawaited(voz.callar());
    } else {
      unawaited(_leer(voz));
    }
  }

  /// Lee el texto y avisa si se escuchó entero (no si lo cortaron).
  Future<void> _leer(Voz voz) async {
    final entero = await voz.leer(widget.texto, duenio: this);
    if (entero && mounted) widget.alTerminar?.call();
  }

  @override
  Widget build(BuildContext context) {
    final color = AppStyleData.of(context).isPlayful
        ? PlayfulColors.blue
        : AppColors.gold;
    return ValueListenableBuilder(
      valueListenable: Voz.instancia.hablando,
      builder: (context, quien, _) {
        final leyendo = quien == this;
        return AnimatedBuilder(
          animation: _latido,
          builder: (context, child) {
            final t = _latido.value;
            return Stack(
              alignment: Alignment.center,
              // El anillo se sale del botón al latir: se dibuja afuera.
              clipBehavior: Clip.none,
              children: [
                // El anillo que se agranda y se apaga: «tócame». Va en
                // Positioned.fill + OverflowBox para que crezca sin cambiar
                // el tamaño del botón: si midiera, el alto de la fila
                // cambiaría en cada cuadro y lo de alrededor se movería.
                if (!leyendo && _latido.isAnimating)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Center(
                        child: OverflowBox(
                          maxWidth: double.infinity,
                          maxHeight: double.infinity,
                          child: Container(
                            width: widget.tamano * (1.2 + t),
                            height: widget.tamano * (1.2 + t),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: color.withValues(alpha: 1 - t),
                                width: 2.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                child!,
              ],
            );
          },
          child: BotonServidor(
            id: 'ui.boton_leer.stop_circle_rounded',
            child: IconButton(
              tooltip: leyendo
                  ? Interfaz.t('ui.boton_leer.parar', 'Parar')
                  : Interfaz.t('ui.boton_leer.escuchar', 'Escuchar'),
              onPressed: _tocar,
              icon: Icon(
                leyendo ? Icons.stop_circle_rounded : Icons.volume_up_rounded,
                size: widget.tamano,
                color: leyendo ? PlayfulColors.red : color,
              ),
            ),
          ),
        );
      },
    );
  }
}
