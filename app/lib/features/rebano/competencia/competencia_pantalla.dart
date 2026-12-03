import 'package:material_ui/material_ui.dart';

import '../../../core/ui/app_background.dart';
import '../../../core/ui/nav_buttons.dart';
import 'competencia_tarjeta.dart';

/// Página de la competencia entre rebaños.
class CompetenciaPantalla extends StatelessWidget {
  const CompetenciaPantalla({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: AppBackground(
      showHills: false,
      child: SafeArea(
        child: Column(
          children: [
            GameTopBar(title: 'Competencia de rebaños'),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(14, 0, 14, 24),
                child: CompetenciaTarjeta(),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
