import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/diseno.dart';
import '../../core/ui/game_image.dart';

/// Las medallas ganadas. No se eligen, no se ponen y no se pierden: se
/// miran. Al tocar una se cuenta de qué mundo es y cómo se gana.
Future<void> abrirMedallas(
  BuildContext context, {
  required List<Accessory> medallas,
  String? dueno,
}) => showDialog<void>(
  context: context,
  builder: (_) => _MedallasVentana(medallas: medallas, dueno: dueno),
);

class _MedallasVentana extends StatefulWidget {
  const _MedallasVentana({required this.medallas, this.dueno});

  final List<Accessory> medallas;

  /// Nombre del jugador si no son las mías (en su perfil).
  final String? dueno;

  @override
  State<_MedallasVentana> createState() => _MedallasVentanaState();
}

class _MedallasVentanaState extends State<_MedallasVentana> {
  /// La que está abierta (se ve su texto), o null.
  String? _abierta;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final medallas = widget.medallas;
    final elegida = medallas.where((m) => m.id == _abierta).firstOrNull;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: const Color(0xFFFFFBF3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextoUnaLinea(
              widget.dueno == null
                  ? Interfaz.t('mascot.medallas_ventana.titulo', 'Mis medallas')
                  : Interfaz.f(
                      'mascot.medallas_ventana.titulo_de',
                      'Medallas de {1}',
                      [widget.dueno!],
                    ),
              estilo: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              Interfaz.f(
                'mascot.medallas_ventana.cuantas',
                'Una por cada mundo completado: {1} de {2}.',
                [medallas.length, _delMapa],
              ),
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                children: [
                  for (final m in medallas)
                    _Medalla(
                      medalla: m,
                      abierta: m.id == _abierta,
                      onTap: () => setState(
                        () => _abierta = m.id == _abierta ? null : m.id,
                      ),
                    ),
                ],
              ),
            ),
            // El texto de la que se tocó: de qué mundo es y cómo se gana.
            if (elegida != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.goldSoft.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      elegida.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (_como(elegida) case final c when c.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(c, style: const TextStyle(fontSize: 13)),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            AppButton(
              id: 'mascot.medallas_ventana.cerrar',
              label: Interfaz.t('mascot.medallas_ventana.listo', 'Listo'),
              color: PlayfulColors.green,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }

  /// Cuántos mundos hay en total (para decir «3 de 19»). Sale del catálogo,
  /// así que al sumar un mundo con su medalla el total cambia solo.
  int get _delMapa {
    final todas =
        AccessoryCatalog.cached?.items
            .where((a) => a.slot == _seccion)
            .length ??
        0;
    return todas > widget.medallas.length ? todas : widget.medallas.length;
  }

  /// Cómo se gana, del contenido: nunca escrito a mano acá.
  String _como(Accessory m) => switch (m.datos['como'] ?? m.datos['texto']) {
    final String s => s,
    _ => '',
  };
}

/// La sección del armario donde viven las medallas (invisible: no se eligen).
const _seccion = 'medalla';

class _Medalla extends StatelessWidget {
  const _Medalla({
    required this.medalla,
    required this.abierta,
    required this.onTap,
  });

  final Accessory medalla;
  final bool abierta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: medalla.name,
    child: BotonServidor(
      id: 'mascot.medallas_ventana.medalla',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: abierta
                ? AppColors.goldSoft.withValues(alpha: 0.35)
                : Colors.transparent,
            shape: BoxShape.circle,
          ),
          child: GameImage(medalla.icono, filterQuality: FilterQuality.high),
        ),
      ),
    ),
  );
}
