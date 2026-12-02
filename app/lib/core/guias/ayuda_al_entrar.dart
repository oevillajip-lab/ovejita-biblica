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
    await mostrarGuia(context, ayuda.pasos);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Ventanita de ayuda o guía: la ovejita, el título, la explicación y los
/// dibujos. Con una página, «¡Entendido!»; con varias, Siguiente, Anterior
/// y Saltar. Con el diseño de niños o de mayores.
Future<void> mostrarGuia(BuildContext context, List<PasoGuia> pasos) {
  if (pasos.isEmpty) return Future.value();
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: _GuiaVentana(pasos: pasos),
    ),
  );
}

class _GuiaVentana extends StatefulWidget {
  const _GuiaVentana({required this.pasos});

  final List<PasoGuia> pasos;

  @override
  State<_GuiaVentana> createState() => _GuiaVentanaState();
}

class _GuiaVentanaState extends State<_GuiaVentana> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final n = widget.pasos.length;
    final ultimo = _i == n - 1;
    return SingleChildScrollView(
      child: VistaPasoGuia(
        paso: widget.pasos[_i],
        pie: n == 1
            ? AppButton(
                label: '¡Entendido!',
                color: PlayfulColors.green,
                onPressed: () => Navigator.of(context).pop(),
              )
            : Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var j = 0; j < n; j++)
                        Container(
                          margin: const EdgeInsets.all(3),
                          width: j == _i ? 20 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: j == _i ? e.acento : e.borde,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Visibility.maintain(
                          visible: _i > 0,
                          child: AppButton(
                            label: 'Anterior',
                            color: Colors.white,
                            compact: true,
                            onPressed: () => setState(() => _i--),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppButton(
                          label: ultimo ? '¡Listo!' : 'Siguiente',
                          color: PlayfulColors.yellow,
                          compact: true,
                          onPressed: () => ultimo
                              ? Navigator.of(context).pop()
                              : setState(() => _i++),
                        ),
                      ),
                    ],
                  ),
                  if (!ultimo)
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        'Saltar',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: e.texto,
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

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
