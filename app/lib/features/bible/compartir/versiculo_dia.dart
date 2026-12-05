import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/app_scope.dart';
import '../../../core/errores/errores.dart';
import '../../../core/resources/recursos.dart';
import '../../../core/theme/app_style.dart';
import '../../../core/ui/app_button.dart';
import '../../desafio/insignia.dart';
import '../bible_repository.dart';
import 'compartir_versiculo.dart';
import '../../../core/ui/boton_leer.dart';
import '../../../core/interfaz/interfaz.dart';

/// Versículo del día: una vez por día, al entrar al inicio (lista en el
/// contenido: assets/biblia/versiculo_dia.json).
Future<void> mostrarVersiculoDelDia(BuildContext context) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final hoy = DateTime.now();
    final clave = '${hoy.year}-${hoy.month}-${hoy.day}';
    if (prefs.getString('versiculo_dia_visto') == clave) return;
    final j = jsonDecode(
      await Recursos.instance.texto('assets/biblia/versiculo_dia.json'),
    ) as Map;
    final lista = [
      for (final r in (j['versiculos'] as List? ?? const [])) '$r',
    ];
    if (lista.isEmpty || !context.mounted) return;
    final dia = hoy.difference(DateTime(2026)).inDays;
    final ref = lista[dia % lista.length].split(':');
    final repo = await BibleRepository.elegida(
      AppScope.of(context).preferences,
    );
    final libro = await repo.book(ref[0]);
    final cap = int.parse(ref[1]);
    final vers = int.parse(ref[2]);
    final texto = (await repo.chapter(
      ref[0],
      cap,
    )).where((v) => v.number == vers).firstOrNull?.text;
    if (libro == null || texto == null || !context.mounted) return;
    await prefs.setString('versiculo_dia_visto', clave);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) {
        final e = EstiloDesafio.de(context);
        return Dialog(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        Interfaz.t(
                          'bible.versiculo_dia.versiculo_del_dia',
                          'Versículo del día',
                        ),
                        style: e.nombre,
                      ),
                    ),
                    BotonLeer(texto: '$texto. ${libro.name} $cap, $vers.'),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '«$texto»',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, height: 1.4, color: e.texto),
                ),
                const SizedBox(height: 8),
                Text(
                  '${libro.name} $cap:$vers',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: e.acento,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        id: 'bible.versiculo_dia.compartir',
                        label: Interfaz.t(
                          'bible.versiculo_dia.compartir_2',
                          'Compartir',
                        ),
                        color: Colors.white,
                        compact: true,
                        onPressed: () {
                          Navigator.of(context).pop();
                          compartirVersiculo(
                            context,
                            libro: libro.id,
                            nombreLibro: libro.name,
                            capitulo: cap,
                            versiculo: vers,
                            texto: texto,
                            version: repo.translation.name,
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppButton(
                        id: 'bible.versiculo_dia.amen',
                        label: Interfaz.t(
                          'bible.versiculo_dia.amen_2',
                          '¡Amén!',
                        ),
                        color: PlayfulColors.green,
                        compact: true,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'versiculo_dia');
  }
}
