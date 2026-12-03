import 'package:material_ui/material_ui.dart';

import '../../../core/ui/app_background.dart';
import '../../../core/ui/nav_buttons.dart';
import 'reto_seccion.dart';

/// Página del reto del rebaño: semillas, reto del día y reto de lectura.
class RetoPantalla extends StatelessWidget {
  const RetoPantalla({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: AppBackground(
      showHills: false,
      child: SafeArea(
        child: Column(
          children: [
            GameTopBar(title: 'Reto de lectura'),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(14, 0, 14, 24),
                child: RetoSeccion(),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
