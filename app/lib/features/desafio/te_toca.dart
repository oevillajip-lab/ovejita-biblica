import 'package:material_ui/material_ui.dart';

import '../../core/interfaz/interfaz.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/diseno.dart';
import 'desafio_repository.dart';
import 'insignia.dart';

/// «¡Te toca!»: lo primero que se ve al entrar a Desafíos cuando alguien me
/// desafió o me pidió la revancha, con el botón para jugar ya mismo.
class TeToca extends StatelessWidget {
  const TeToca({super.key, required this.desafio, required this.onJugar});

  final Desafio desafio;
  final VoidCallback onJugar;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final d = desafio;
    final que = d.revanchaDe != null
        ? Interfaz.t('desafio.te_toca.pide_revancha', 'te pide la revancha en')
        : Interfaz.t('desafio.te_toca.te_desafio', 'te desafió a');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: e.tarjeta(destacar: true),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextoUnaLinea(
                  Interfaz.t('desafio.te_toca.titulo', '¡Te toca!'),
                  estilo: e.nombre,
                ),
                const SizedBox(height: 2),
                Text('${d.otroNombre} $que ${d.juego.nombre}', style: e.suave),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: AppButton(
              id: 'desafio.te_toca.jugar',
              label: Interfaz.t('desafio.te_toca.jugar_texto', 'Jugar'),
              color: PlayfulColors.orange,
              compact: true,
              onPressed: onJugar,
            ),
          ),
        ],
      ),
    );
  }
}
