import 'package:material_ui/material_ui.dart';

import '../ui/app_background.dart';
import '../ui/scene_text.dart';
import 'interfaz.dart';

/// Ruta de pantalla que el servidor puede apagar («vuelve pronto») o
/// agrandar/achicar la letra. La pantalla se reconoce por el nombre de su
/// clase (RebanoScreen, RankingScreen…), así que sirve para todas sin
/// tocarlas una por una.
class RutaServidor<T> extends MaterialPageRoute<T> {
  RutaServidor({
    required super.builder,
    super.settings,
    super.fullscreenDialog,
  });

  @override
  Widget buildContent(BuildContext context) =>
      PantallaServidor(child: super.buildContent(context));
}

class PantallaServidor extends StatelessWidget {
  const PantallaServidor({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = Interfaz.pantalla(child.runtimeType.toString());
    if (p == null) return child;
    if (p.apagada) {
      return Scaffold(
        body: AppBackground(
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SceneText(
                      Interfaz.t('interfaz.vuelve_pronto', 'Vuelve pronto'),
                      fontSize: 28,
                    ),
                    const SizedBox(height: 12),
                    SceneText(
                      p.mensaje ??
                          Interfaz.t(
                            'interfaz.no_disponible',
                            'Esto no está disponible por ahora.',
                          ),
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                    const SizedBox(height: 20),
                    TextButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: Text(Interfaz.t('interfaz.volver', 'Volver')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    final conHalo = p.halo == null
        ? child
        : Halo(forzado: p.halo, child: child);
    if (p.escalaTexto == 1) return conHalo;
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(
        textScaler: TextScaler.linear(mq.textScaler.scale(1) * p.escalaTexto),
      ),
      child: conHalo,
    );
  }
}
