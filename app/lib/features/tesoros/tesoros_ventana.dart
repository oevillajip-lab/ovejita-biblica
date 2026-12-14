import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/diseno.dart';
import '../../core/ui/game_image.dart';
import 'tesoros_datos.dart';

/// Lo ganado jugando, en dos pestañas: Medallas y Tesoros. Solo se ve lo que
/// ya se ganó. Al tocar uno se cuenta cómo se gana. Sirve para los propios y
/// para los de otro jugador (en su perfil).
Future<void> abrirTesoros(
  BuildContext context, {
  required TesorosDe tesoros,
  String? dueno,
}) => showDialog<void>(
  context: context,
  builder: (_) => _TesorosVentana(tesoros: tesoros, dueno: dueno),
);

class _TesorosVentana extends StatefulWidget {
  const _TesorosVentana({required this.tesoros, this.dueno});

  final TesorosDe tesoros;

  /// Nombre del jugador si no son los míos (en su perfil).
  final String? dueno;

  @override
  State<_TesorosVentana> createState() => _TesorosVentanaState();
}

class _TesorosVentanaState extends State<_TesorosVentana> {
  /// Pestaña abierta: las medallas, o los tesoros si no tiene medallas.
  late bool _enMedallas = widget.tesoros.medallas.isNotEmpty ||
      widget.tesoros.tesoros.isEmpty;

  /// El que está abierto (se ve su texto), o null.
  String? _abierto;

  List<Accessory> get _lista =>
      _enMedallas ? widget.tesoros.medallas : widget.tesoros.tesoros;

  void _cambiar({required bool medallas}) => setState(() {
    _enMedallas = medallas;
    _abierto = null;
  });

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final lista = _lista;
    final elegido = lista.where((a) => a.id == _abierto).firstOrNull;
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
                  ? Interfaz.t('tesoros.tesoros_ventana.titulo', 'Mis tesoros')
                  : Interfaz.f(
                      'tesoros.tesoros_ventana.titulo_de',
                      'Tesoros de {1}',
                      [widget.dueno!],
                    ),
              estilo: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _Pestana(
                    id: 'tesoros.tesoros_ventana.pestana_medallas',
                    texto: Interfaz.f(
                      'tesoros.tesoros_ventana.medallas',
                      'Medallas ({1})',
                      [widget.tesoros.medallas.length],
                    ),
                    activa: _enMedallas,
                    onTap: () => _cambiar(medallas: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Pestana(
                    id: 'tesoros.tesoros_ventana.pestana_tesoros',
                    texto: Interfaz.f(
                      'tesoros.tesoros_ventana.tesoros',
                      'Tesoros ({1})',
                      [widget.tesoros.tesoros.length],
                    ),
                    activa: !_enMedallas,
                    onTap: () => _cambiar(medallas: false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _enMedallas
                  ? Interfaz.f(
                      'tesoros.tesoros_ventana.medallas_cuantas',
                      'Una por cada mundo completado: {1} de {2}.',
                      [lista.length, _delMapa],
                    )
                  : Interfaz.t(
                      'tesoros.tesoros_ventana.tesoros_texto',
                      'Premios que se ganan jugando: no se compran.',
                    ),
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: lista.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        _enMedallas
                            ? Interfaz.t(
                                'tesoros.tesoros_ventana.sin_medallas',
                                'Todavía no hay medallas.',
                              )
                            : Interfaz.t(
                                'tesoros.tesoros_ventana.sin_tesoros',
                                'Todavía no hay tesoros.',
                              ),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  : GridView.count(
                      crossAxisCount: 4,
                      shrinkWrap: true,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      children: [
                        for (final a in lista)
                          _Pieza(
                            accesorio: a,
                            abierta: a.id == _abierto,
                            onTap: () => setState(
                              () => _abierto = a.id == _abierto ? null : a.id,
                            ),
                          ),
                      ],
                    ),
            ),
            // El texto del que se tocó: cómo se gana.
            if (elegido != null) ...[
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
                      elegido.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (_como(elegido) case final c when c.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(c, style: const TextStyle(fontSize: 13)),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            AppButton(
              id: 'tesoros.tesoros_ventana.cerrar',
              label: Interfaz.t('tesoros.tesoros_ventana.listo', 'Listo'),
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
            .where((a) => a.slot == seccionMedalla)
            .length ??
        0;
    final ganadas = widget.tesoros.medallas.length;
    return todas > ganadas ? todas : ganadas;
  }

  /// Cómo se gana, del contenido: nunca escrito a mano acá.
  String _como(Accessory a) => switch (a.datos['como'] ?? a.datos['texto']) {
    final String s when s.isNotEmpty => s,
    _ => a.texto,
  };
}

class _Pestana extends StatelessWidget {
  const _Pestana({
    required this.id,
    required this.texto,
    required this.activa,
    required this.onTap,
  });

  final String id;
  final String texto;
  final bool activa;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => BotonServidor(
    id: id,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: activa ? PlayfulColors.yellow : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: PlayfulColors.outline, width: 2),
        ),
        child: TextoUnaLinea(
          texto,
          estilo: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
      ),
    ),
  );
}

class _Pieza extends StatelessWidget {
  const _Pieza({
    required this.accesorio,
    required this.abierta,
    required this.onTap,
  });

  final Accessory accesorio;
  final bool abierta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: accesorio.name,
    child: BotonServidor(
      id: 'tesoros.tesoros_ventana.pieza',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: abierta
                ? AppColors.goldSoft.withValues(alpha: 0.35)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: GameImage(
            accesorio.icono,
            filterQuality: FilterQuality.high,
          ),
        ),
      ),
    ),
  );
}
