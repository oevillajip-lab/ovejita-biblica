// Inicio: avisos y eventos que manda el servidor (tarjetas que se cierran,
// premio extra con su «×3», maratón con su ranking).
part of '../home_screen.dart';

extension _HomeAvisosServidor on _HomeScreenState {
  /// Carga eventos, avisos y textos del servidor (al entrar y cada 5 min).
  void _cargarServidor() {
    final cliente = widget.state.client;
    unawaited(
      EventosServidor.instancia.cargar(cliente).then((_) => _guiasQueSeAbren()),
    );
    unawaited(MensajesServidor.cargar(cliente));
  }

  /// Avisos con «abrir»: su guía sale sola, una vez (después el aviso se
  /// cierra en el servidor).
  Future<void> _guiasQueSeAbren() async {
    final ev = EventosServidor.instancia;
    for (final a in ev.anuncios.where((a) => a.abrir && a.guia != null)) {
      if (!mounted || !_avisosAbiertos.add(a.id)) continue;
      await _verGuia(a.guia!);
      await ev.cerrarAnuncio(widget.state.client, a.id);
    }
  }

  Future<void> _verGuia(String nombre) async {
    await Guias.cargar();
    final pasos = Guias.guia(nombre);
    if (pasos == null || !mounted) return;
    await mostrarGuia(context, pasos);
  }

  Widget _avisosServidor() => ListenableBuilder(
    listenable: EventosServidor.instancia,
    builder: (context, _) {
      final ev = EventosServidor.instancia;
      final tarjetas = [
        for (final a in ev.anuncios)
          _TarjetaServidor(
            titulo: a.titulo,
            texto: a.texto,
            imagen: a.imagen,
            boton: a.guia == null ? null : 'Ver guía',
            onBoton: a.guia == null ? null : () => unawaited(_verGuia(a.guia!)),
            onCerrar: () =>
                unawaited(ev.cerrarAnuncio(widget.state.client, a.id)),
          ),
        for (final e in ev.eventos)
          _TarjetaServidor(
            titulo: e.titulo,
            texto: e.mensaje,
            imagen: e.imagen,
            etiqueta: e.esMaraton ? null : e.etiqueta,
            hasta: e.hasta,
            boton: e.esMaraton ? 'Ver ranking' : null,
            onBoton: e.esMaraton
                ? () => _open(MaratonScreen(evento: e), recursos: false)
                : null,
          ),
      ];
      if (tarjetas.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(children: tarjetas),
      );
    },
  );
}

/// Tarjeta del servidor: título, texto, dibujo opcional, «×3», cuánto
/// falta, un botón y la X para cerrarla (los avisos).
class _TarjetaServidor extends StatelessWidget {
  const _TarjetaServidor({
    required this.titulo,
    required this.texto,
    this.imagen,
    this.etiqueta,
    this.hasta,
    this.boton,
    this.onBoton,
    this.onCerrar,
  });

  final String titulo;
  final String texto;
  final String? imagen;
  final String? etiqueta;
  final DateTime? hasta;
  final String? boton;
  final VoidCallback? onBoton;
  final VoidCallback? onCerrar;

  String? get _falta {
    final h = hasta;
    if (h == null) return null;
    final f = h.difference(DateTime.now());
    if (f.inHours >= 24) return 'Hasta el ${h.day}/${h.month}';
    if (f.inHours >= 1) return 'Termina en ${f.inHours} h';
    return 'Termina en ${f.inMinutes.clamp(1, 59)} min';
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final img = imagen;
    final falta = _falta;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: e.tarjeta(destacar: true),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (etiqueta != null)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: _EtiquetaFija(texto: etiqueta!, imagen: img),
              )
            else if (img != null)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: SizedBox(width: 48, height: 48, child: GameImage(img)),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextoUnaLinea(titulo, estilo: e.nombre),
                  if (texto.isNotEmpty)
                    Text(texto, style: TextStyle(fontSize: 14, color: e.texto)),
                  if (falta != null)
                    Text(
                      falta,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: e.acento,
                      ),
                    ),
                  if (boton != null) ...[
                    const SizedBox(height: 6),
                    SizedBox(
                      width: 150,
                      child: AppButton(
                        label: boton!,
                        color: PlayfulColors.red,
                        compact: true,
                        onPressed: onBoton,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onCerrar != null)
              IconButton(
                tooltip: 'Cerrar',
                onPressed: onCerrar,
                icon: Icon(Icons.close_rounded, color: e.texto),
              ),
          ],
        ),
      ),
    );
  }
}

/// El «×3» de la tarjeta de evento (dibujo girando con el número).
class _EtiquetaFija extends StatelessWidget {
  const _EtiquetaFija({required this.texto, required this.imagen});

  final String texto;
  final String? imagen;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 52,
    height: 52,
    child: Stack(
      alignment: Alignment.center,
      children: [
        GameImage(imagen ?? imagenPremioEvento),
        Text(
          texto,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            shadows: [Shadow(color: PlayfulColors.outline, blurRadius: 3)],
          ),
        ),
      ],
    ),
  );
}
