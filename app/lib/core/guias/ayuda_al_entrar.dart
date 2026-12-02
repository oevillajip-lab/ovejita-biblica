import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../features/desafio/insignia.dart';
import '../../features/mascot/mascot_avatar.dart';
import '../app_scope.dart';
import '../mascot/mascot_mood.dart';
import '../theme/app_style.dart';
import '../ui/app_button.dart';
import '../ui/economy_icons.dart';
import '../ui/game_image.dart';
import 'guias.dart';

/// La primera vez que se entra a un lugar, muestra su ayuda (una sola
/// ventanita). [clave] es el lugar en guias.json («armario», «juego:honda»…).
class AyudaAlEntrar extends StatefulWidget {
  const AyudaAlEntrar({super.key, required this.clave, required this.child});

  final String? clave;
  final Widget child;

  @override
  State<AyudaAlEntrar> createState() => _AyudaAlEntrarState();
}

class _AyudaAlEntrarState extends State<AyudaAlEntrar> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_quizas()));
  }

  Future<void> _quizas() async {
    final clave = widget.clave;
    if (clave == null || !mounted) return;
    final app = AppScope.maybeOf(context);
    final usuario = app?.auth.currentUser?.id;
    if (usuario == null) return;
    await Guias.cargar();
    final ayuda = Guias.ayuda(clave);
    if (ayuda == null || !mounted) return;
    if (await Guias.yaVista(usuario, clave, ayuda.version)) return;
    await Guias.marcarVista(usuario, clave, ayuda.version);
    if (!mounted) return;
    await mostrarAyuda(context, ayuda);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Ventanita de ayuda: la ovejita, el título, la explicación, los dibujos
/// y «¡Entendido!». Con el diseño de niños o de mayores.
Future<void> mostrarAyuda(BuildContext context, PasoGuia ayuda) =>
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 22),
        child: VistaPasoGuia(
          paso: ayuda,
          pie: AppButton(
            label: '¡Entendido!',
            color: PlayfulColors.green,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    );

/// Un paso de guía dibujado (lo usan la ventanita y la guía completa).
class VistaPasoGuia extends StatelessWidget {
  const VistaPasoGuia({super.key, required this.paso, this.pie});

  final PasoGuia paso;
  final Widget? pie;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final mascot = AppScope.maybeOf(context)?.mascot;
    final gesto =
        MascotMood.values.where((m) => m.name == paso.gesto).firstOrNull ??
        MascotMood.happy;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: e.tarjeta(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mascot != null)
            MascotAvatar(
              characterId: mascot.characterId,
              mood: gesto,
              accessories: mascot.equippedAccessories,
              size: 110,
            ),
          Text(
            paso.titulo,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: e.ninos ? 22 : 19,
              fontWeight: FontWeight.w800,
              color: e.texto,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            paso.textoPara(ninos: e.ninos),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, height: 1.4, color: e.texto),
          ),
          if (paso.imagenes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                for (final i in paso.imagenes)
                  SizedBox(width: 52, height: 52, child: _dibujo(i)),
              ],
            ),
          ],
          if (pie != null) ...[const SizedBox(height: 16), pie!],
        ],
      ),
    );
  }

  /// Dibujos del contenido, o los que hace el juego («icono:espiga»…).
  static Widget _dibujo(String ruta) => switch (ruta) {
    'icono:espiga' => const EspigaIcon(size: 52),
    'icono:talento' => const TalentoIcon(size: 52),
    'icono:lampara' => const LamparaIcon(size: 52),
    _ => GameImage(ruta),
  };
}
