import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../accessories/accessory_catalog.dart';
import '../app_scope.dart';
import '../destinos/destinos.dart';
import '../errores/errores.dart';
import '../interfaz/interfaz.dart';
import '../servidor/red.dart';
import '../sound/sonidos.dart';
import '../theme/app_colors.dart';
import '../theme/app_style.dart';
import '../ui/app_button.dart';
import '../ui/game_dialog.dart';
import '../ui/game_image.dart';
import '../ui/rewards.dart';

/// Un premio, venga de donde venga (logro, reto…). Lo arma y lo entrega el
/// servidor (`_premio_normal`, `_dar_premio`); acá solo se muestra.
///
/// Un número suelto vale como talentos (así llegaban los logros de antes).
@immutable
class Premio {
  const Premio({
    this.talentos = 0,
    this.espigas = 0,
    this.lamparas = 0,
    this.accesorios = const [],
  });

  final int talentos;
  final int espigas;
  final int lamparas;

  /// Ids de accesorios del catálogo.
  final List<String> accesorios;

  bool get vacio =>
      talentos <= 0 && espigas <= 0 && lamparas <= 0 && accesorios.isEmpty;

  factory Premio.desdeJson(Object? j) {
    if (j is num) return Premio(talentos: j.toInt());
    if (j is! Map) return const Premio();
    int n(String k) => j[k] is num ? (j[k] as num).toInt() : 0;
    final acc = j['accesorios'];
    return Premio(
      talentos: n('talentos'),
      espigas: n('espigas'),
      lamparas: n('lamparas'),
      accesorios: [
        if (j['accesorio'] is String) j['accesorio'] as String,
        if (acc is List)
          for (final a in acc)
            if (a is String) a,
      ],
    );
  }
}

/// El premio a la vista: talentos, espigas y lámparas con sus íconos, y
/// cada accesorio con su dibujo y su nombre.
class PremioVista extends StatelessWidget {
  const PremioVista({
    super.key,
    required this.premio,
    this.size = 18,
    this.centrado = false,
  });

  final Premio premio;
  final double size;
  final bool centrado;

  @override
  Widget build(BuildContext context) {
    final catalogo = AccessoryCatalog.cached;
    return Column(
      crossAxisAlignment: centrado
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        RewardRow(
          espigas: premio.espigas,
          talentos: premio.talentos,
          lamps: premio.lamparas,
          size: size,
          alignment: centrado
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
        ),
        if (premio.accesorios.isNotEmpty)
          Wrap(
            alignment: centrado ? WrapAlignment.center : WrapAlignment.start,
            spacing: 10,
            runSpacing: 6,
            children: [
              for (final id in premio.accesorios)
                if (catalogo?.byId(id) case final a?)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox.square(
                        dimension: size * 2.2,
                        child: GameImage(a.icono),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        a.name,
                        style: TextStyle(
                          fontSize: size * 0.85,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
            ],
          ),
      ],
    );
  }
}

/// Festeja lo que se acaba de ganar: una ventana por cada cosa, con su
/// premio a la vista.
Future<void> festejarPremios(
  BuildContext context,
  List<(String, Premio)> ganados,
) async {
  for (final (titulo, premio) in ganados) {
    if (!context.mounted) return;
    unawaited(Sonidos.instance.tocar('abrir'));
    await showDialog<void>(
      context: context,
      builder: (context) {
        final playful = AppStyleData.of(context).isPlayful;
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 28,
            vertical: 24,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
            decoration: gameCardDecoration(playful),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  Interfaz.t('premios.premio.reto_cumplido', '¡Reto cumplido!'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: playful ? AppColors.textPrimary : AppColors.gold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  titulo,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 14),
                PremioVista(premio: premio, size: 22, centrado: true),
                const SizedBox(height: 18),
                if (premio.accesorios.isNotEmpty) ...[
                  AppButton(
                    id: 'premios.premio.ver',
                    label: Interfaz.t('premios.premio.ver', 'Ver'),
                    color: PlayfulColors.orange,
                    onPressed: () {
                      Navigator.of(context).pop();
                      unawaited(
                        Destinos.ir('accesorio:${premio.accesorios.first}'),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                AppButton(
                  id: 'premios.premio.genial',
                  label: Interfaz.t('premios.premio.genial_2', '¡Genial!'),
                  color: PlayfulColors.green,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Lista de retos recién cumplidos que manda el servidor.
List<(String, Premio)> retosCumplidos(Object? datos) => [
  if (datos is List)
    for (final r in datos)
      if (r is Map) ('${r['titulo'] ?? ''}', Premio.desdeJson(r['premio'])),
];

/// Al terminar una partida: si con ella se cumplió algún reto, el servidor
/// lo paga y acá se festeja. Sin conexión no pasa nada (se revisa la
/// próxima vez).
Future<void> revisarRetos(BuildContext context) async {
  final app = AppScope.of(context);
  // Sin conexión los retos los revisa el servidor al recibir la partida.
  if (app.auth.currentUser == null || app.offline) return;
  try {
    final r = await app.client
        .rpc<dynamic>('retos_revisar')
        .timeout(Red.instancia.espera);
    final ganados = retosCumplidos(r);
    if (ganados.isEmpty || !context.mounted) return;
    unawaited(app.loadMapProgress());
    await festejarPremios(context, ganados);
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'premios.revisar_retos');
  }
}
