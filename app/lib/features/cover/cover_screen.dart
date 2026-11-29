import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../settings/settings_screen.dart';
import 'magic_title.dart';

/// Portada del juego: escena animada, el logo de Ovi entra con un salto, abajo
/// se escribe "aventura bíblica" como por arte de magia y aparece JUGAR.
/// Mientras la app se conecta, JUGAR muestra "Cargando...".
class CoverScreen extends StatefulWidget {
  const CoverScreen({super.key, required this.state});

  /// null mientras la app se está conectando.
  final AppState? state;

  @override
  State<CoverScreen> createState() => _CoverScreenState();
}

class _CoverScreenState extends State<CoverScreen>
    with TickerProviderStateMixin {
  /// Entrada: logo (0–35 %), texto mágico (35–85 %), botones (80–100 %).
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3400),
  )..forward();

  /// Reloj continuo para el flotar del logo y las chispas.
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  )..repeat();

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  double _phase(double from, double to) =>
      ((_intro.value - from) / (to - from)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final st = widget.state;
    final ready = st != null && st.stage != AppStage.loading;

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => AnimatedBuilder(
              animation: Listenable.merge([_intro, _loop]),
              builder: (context, _) {
                final seconds = _loop.value * 60;
                final logoIn = _phase(0.0, 0.35);
                final textIn = _phase(0.35, 0.85);
                final buttonsIn = Curves.easeOut.transform(_phase(0.8, 1.0));
                // Salto con rebote al entrar, después flota suavemente.
                final scale = Curves.elasticOut.transform(logoIn);
                final float = logoIn >= 1 ? math.sin(seconds * 1.6) * 6 : 0.0;
                final tilt = (1 - Curves.easeOut.transform(logoIn)) * -0.35;

                final logoSize = math.min(
                  box.maxWidth * 0.86,
                  box.maxHeight * 0.44,
                );
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 16,
                  ),
                  child: Column(
                    children: [
                      const Spacer(flex: 2),
                      Opacity(
                        opacity: Curves.easeOut.transform(_phase(0.0, 0.12)),
                        child: Transform.translate(
                          offset: Offset(0, float),
                          child: Transform.rotate(
                            angle: tilt,
                            child: Transform.scale(
                              scale: 0.2 + 0.8 * scale,
                              child: _Logo(size: logoSize),
                            ),
                          ),
                        ),
                      ),
                      MagicTitle(
                        text: 'aventura bíblica',
                        progress: textIn,
                        sparkle: seconds,
                        fontSize: math.min(42, box.maxWidth * 0.105),
                      ),
                      const Spacer(flex: 3),
                      Opacity(
                        opacity: buttonsIn,
                        child: Transform.translate(
                          offset: Offset(0, (1 - buttonsIn) * 40),
                          child: Column(
                            children: [
                              AppButton(
                                label: ready ? 'JUGAR' : 'Cargando...',
                                color: PlayfulColors.yellow,
                                busy: !ready,
                                onPressed: ready && buttonsIn > 0.5
                                    ? st.leaveCover
                                    : null,
                              ),
                              const SizedBox(height: 14),
                              if (ready && st.stage == AppStage.ready)
                                SizedBox(
                                  width: 180,
                                  child: AppButton(
                                    label: 'Ajustes',
                                    compact: true,
                                    color: PlayfulColors.blue,
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            SettingsScreen(state: st),
                                      ),
                                    ),
                                  ),
                                )
                              else
                                const SizedBox(height: 54),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Logo con un resplandor suave y redondo detrás (sin bordes), para que se
/// lea también de noche.
class _Logo extends StatelessWidget {
  const _Logo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (playful)
            Container(
              width: size * 0.7,
              height: size * 0.7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0x33FFFFFF),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0x66FFFFFF),
                    blurRadius: size * 0.25,
                    spreadRadius: size * 0.08,
                  ),
                ],
              ),
            ),
          Image.asset(
            'assets/branding/logo.png',
            fit: BoxFit.contain,
            semanticLabel: 'Ovi',
          ),
        ],
      ),
    );
  }
}
