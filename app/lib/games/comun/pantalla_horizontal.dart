import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/interfaz/interfaz.dart';
import '../../core/theme/app_style.dart';

/// Juego que se juega solo acostado (como la gran aventura): al entrar, la
/// pantalla gira sola a horizontal y esconde las barras del teléfono; al
/// salir, vuelve todo como estaba. Mientras el teléfono sigue parado (el
/// instante del giro, o si el sistema no gira solo), pide girarlo.
class PantallaHorizontal extends StatefulWidget {
  const PantallaHorizontal({super.key, required this.child});

  final Widget child;

  @override
  State<PantallaHorizontal> createState() => _PantallaHorizontalState();
}

class _PantallaHorizontalState extends State<PantallaHorizontal> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    // El resto de la app se ve siempre parada: al salir vuelve a vertical
    // sola, aunque el teléfono siga inclinado.
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.orientationOf(context) == Orientation.landscape) {
      return widget.child;
    }
    return Scaffold(
      backgroundColor: PlayfulColors.skyBottom,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _TelefonoGirando(),
            const SizedBox(height: 24),
            Text(
              Interfaz.t(
                'comun.pantalla_horizontal.gira',
                'Gira el teléfono para jugar',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: PlayfulColors.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// El teléfono que se acuesta y se vuelve a parar, para mostrar el giro.
class _TelefonoGirando extends StatefulWidget {
  const _TelefonoGirando();

  @override
  State<_TelefonoGirando> createState() => _TelefonoGirandoState();
}

class _TelefonoGirandoState extends State<_TelefonoGirando>
    with SingleTickerProviderStateMixin {
  late final AnimationController _giro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _giro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _giro,
    builder: (context, child) {
      // Quieto, gira un cuarto de vuelta y se queda acostado un rato.
      final t = Curves.easeInOut.transform(
        ((_giro.value - 0.2) / 0.4).clamp(0.0, 1.0),
      );
      return Transform.rotate(angle: -t * 1.5708, child: child);
    },
    child: const Icon(
      Icons.stay_current_portrait_rounded,
      size: 96,
      color: PlayfulColors.outline,
    ),
  );
}

/// Pantalla que se ve parada (como el ranking abierto desde un juego
/// horizontal): al entrar gira a vertical con las barras del teléfono; al
/// salir, si [volverAcostado], el juego de atrás vuelve a horizontal.
class PantallaVertical extends StatefulWidget {
  const PantallaVertical({
    super.key,
    required this.child,
    this.volverAcostado = false,
  });

  final Widget child;
  final bool volverAcostado;

  @override
  State<PantallaVertical> createState() => _PantallaVerticalState();
}

class _PantallaVerticalState extends State<PantallaVertical> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  @override
  void dispose() {
    if (widget.volverAcostado) {
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
