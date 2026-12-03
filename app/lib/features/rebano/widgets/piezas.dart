// Rebaño: emblema, tarjeta y hoja para escribir.
part of '../rebano_screen.dart';

/// Emblema del rango de un rebaño (sin imagen todavía, la insignia base).
class EmblemaRebano extends StatelessWidget {
  const EmblemaRebano({super.key, required this.rango, this.size = 72});

  final RangoRebano? rango;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: GameImage(rango?.emblema ?? 'assets/rebanos/rango-1.png'),
  );
}

/// Tarjeta con lo de la izquierda, título, detalle y una acción.
class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.titulo,
    required this.detalle,
    this.izquierda,
    this.accion,
    this.extra,
    this.destacar = false,
  });

  final String titulo;
  final String detalle;
  final Widget? izquierda;

  /// Debajo del texto (por ejemplo, las perlas).
  final Widget? extra;
  final Widget? accion;
  final bool destacar;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: e.tarjeta(destacar: destacar),
        child: Row(
          children: [
            if (izquierda case final w?) ...[w, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: e.nombre,
                  ),
                  if (detalle.isNotEmpty)
                    Text(
                      detalle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: e.suave,
                    ),
                  if (extra case final w?) ...[const SizedBox(height: 2), w],
                ],
              ),
            ),
            if (accion case final a?) ...[const SizedBox(width: 10), a],
          ],
        ),
      ),
    );
  }
}

/// Pide un texto corto (nombre del rebaño o código) en una hoja de abajo.
Future<String?> _pedirTexto(
  BuildContext context, {
  required String titulo,
  required String pista,
  required String boton,
  required int largo,
  String? aviso,
}) => showModalBottomSheet<String>(
  context: context,
  backgroundColor: Colors.white,
  isScrollControlled: true,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (_) => _HojaTexto(
    titulo: titulo,
    pista: pista,
    boton: boton,
    largo: largo,
    aviso: aviso,
  ),
);

class _HojaTexto extends StatefulWidget {
  const _HojaTexto({
    required this.titulo,
    required this.pista,
    required this.boton,
    required this.largo,
    this.aviso,
  });

  /// Texto chico debajo del título (por ejemplo, que no se cambia más).
  final String? aviso;
  final String titulo;
  final String pista;
  final String boton;
  final int largo;

  @override
  State<_HojaTexto> createState() => _HojaTextoState();
}

class _HojaTextoState extends State<_HojaTexto> {
  final _control = TextEditingController();

  @override
  void dispose() {
    _control.dispose();
    super.dispose();
  }

  void _listo() {
    final t = _control.text.trim();
    if (t.isNotEmpty) Navigator.pop(context, t);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      24,
      20,
      24,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.titulo,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        if (widget.aviso case final aviso?) ...[
          const SizedBox(height: 6),
          Text(
            aviso,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: 14),
        TextField(
          controller: _control,
          autofocus: true,
          maxLength: widget.largo,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: (_) => _listo(),
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
          decoration: InputDecoration(
            hintText: widget.pista,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.goldSoft),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.gold, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 8),
        AppButton(
          label: widget.boton,
          color: PlayfulColors.green,
          onPressed: _listo,
        ),
      ],
    ),
  );
}

/// El código del rebaño, chiquito junto al nombre, con un ícono sutil para
/// copiarlo.
class _CodigoRebano extends StatelessWidget {
  const _CodigoRebano({
    required this.codigo,
    required this.color,
    required this.onCopiar,
  });

  final String codigo;
  final Color color;
  final VoidCallback onCopiar;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: onCopiar,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: TextoUnaLinea(
              '#$codigo',
              estilo: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color.withValues(alpha: 0.7),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.copy_rounded,
            size: 14,
            color: color.withValues(alpha: 0.55),
          ),
        ],
      ),
    ),
  );
}

/// Engranaje pequeño del cuadro del rebaño (abre copiar código y salir).
class _Engranaje extends StatelessWidget {
  const _Engranaje({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onTap,
    tooltip: 'Ajustes del rebaño',
    visualDensity: VisualDensity.compact,
    icon: Icon(
      Icons.settings_rounded,
      size: 22,
      color: EstiloDesafio.de(context).texto.withValues(alpha: 0.6),
    ),
  );
}
