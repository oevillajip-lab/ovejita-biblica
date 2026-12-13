import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../accessories/accessory_catalog.dart';
import '../destinos/destinos.dart';
import '../interfaz/interfaz.dart';
import '../sound/sonidos.dart';
import '../theme/app_colors.dart';
import '../theme/app_style.dart';
import '../ui/app_button.dart';
import '../ui/game_dialog.dart';
import '../ui/game_image.dart';

/// El ÚNICO cartel de «¡Ganaste!»: dice qué se ganó (nombre y dibujo) y su
/// botón «Ver» lleva a ese accesorio en el armario, marcado «¡Nuevo!».
///
/// [ids] son accesorios del catálogo; los que no están (todavía no bajaron)
/// se ignoran. Si no queda ninguno, no muestra nada.
Future<void> mostrarGanaste(
  BuildContext context,
  List<String> ids, {
  String? titulo,
}) async {
  final catalogo = AccessoryCatalog.cached ?? await AccessoryCatalog.load();
  final cosas = [
    for (final id in ids)
      if (catalogo.byId(id) case final a?) a,
  ];
  if (cosas.isEmpty || !context.mounted) return;
  unawaited(Sonidos.instance.tocar('abrir'));
  final ver = await showDialog<bool>(
    context: context,
    builder: (context) {
      final playful = AppStyleData.of(context).isPlayful;
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
          decoration: gameCardDecoration(playful),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                titulo ??
                    (cosas.length == 1
                        ? Interfaz.t(
                            'avisos.cartel_ganaste.ganaste_uno',
                            '¡Ganaste un accesorio!',
                          )
                        : Interfaz.f(
                            'avisos.cartel_ganaste.ganaste_varios',
                            '¡Ganaste {1} accesorios!',
                            [cosas.length],
                          )),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: playful ? AppColors.textPrimary : AppColors.gold,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 14,
                runSpacing: 10,
                children: [
                  for (final a in cosas.take(6))
                    SizedBox(
                      width: 92,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox.square(
                            dimension: 80,
                            child: GameImage(a.icono),
                          ),
                          Text(
                            a.name,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              AppButton(
                id: 'avisos.cartel_ganaste.ver',
                label: Interfaz.t('avisos.cartel_ganaste.ver', 'Ver'),
                color: PlayfulColors.orange,
                onPressed: () => Navigator.of(context).pop(true),
              ),
              const SizedBox(height: 8),
              AppButton(
                id: 'avisos.cartel_ganaste.genial',
                label: Interfaz.t('avisos.cartel_ganaste.genial', '¡Genial!'),
                color: PlayfulColors.green,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      );
    },
  );
  if (ver == true) await Destinos.ir('accesorio:${cosas.first.id}');
}
