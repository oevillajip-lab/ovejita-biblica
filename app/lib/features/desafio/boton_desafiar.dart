import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_style.dart';
import '../../core/ui/app_button.dart';
import 'elegir_amigo_screen.dart';
import '../../core/interfaz/interfaz.dart';

/// «Desafiar» en el perfil de otro jugador (amigo o no, siempre de tu edad:
/// el servidor decide si se puede).
class BotonDesafiar extends StatelessWidget {
  const BotonDesafiar({super.key, required this.pid});

  final String pid;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Center(
      child: SizedBox(
        width: 200,
        child: AppButton(
          id: 'desafio.boton_desafiar.desafiar',
          label: Interfaz.t('desafio.boton_desafiar.desafiar_2', 'Desafiar'),
          color: PlayfulColors.orange,
          compact: true,
          onPressed: () => unawaited(desafiarDesdeAmigos(context, pid)),
        ),
      ),
    ),
  );
}
