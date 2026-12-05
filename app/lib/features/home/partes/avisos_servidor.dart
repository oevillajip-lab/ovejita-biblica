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
    unawaited(_comprobarHora());
    unawaited(_cargarDesbloqueos());
    unawaited(_cargarRacha());
    unawaited(DisenoDatos.cargar());
    unawaited(Temas.instancia.cargar());
  }

  /// Racha de días seguidos: avisa al subir y cuando hay premio.
  Future<void> _cargarRacha() async {
    try {
      final r = await widget.state.client.rpc<dynamic>('racha_hoy');
      if (r is! Map || !mounted) return;
      final actual = (r['actual'] as num?)?.toInt() ?? 0;
      final premio = r['premio'];
      if (premio is Map) {
        unawaited(widget.state.loadWallet());
        showGameToast(
          context,
          Interfaz.f(
            'home.avisos_servidor.dias_seguidos_ganaste_un_premio',
            '🔥 ¡{1} días seguidos! Ganaste un premio.',
            [actual],
          ),
        );
      } else if (r['hoy'] == true && actual > 1 && _rachaAvisada != actual) {
        showGameToast(
          context,
          Interfaz.f(
            'home.avisos_servidor.racha_dias_seguidos',
            '🔥 Racha: {1} días seguidos',
            [actual],
          ),
        );
      }
      _rachaAvisada = actual;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'inicio.racha');
    }
  }

  /// Juegos con candado (y el regalo de bienvenida de los nuevos).
  Future<void> _cargarDesbloqueos() async {
    final d = JuegosDesbloqueo.instancia;
    await d.cargar(widget.state.client);
    if (!mounted) return;
    // Los candados de la grilla de minijuegos se ponen al día.
    _redibujar(() {});
    if (d.regalo > 0) {
      unawaited(widget.state.loadWallet());
      showGameToast(
        context,
        Interfaz.f(
          'home.avisos_servidor.regalo_de_bienvenida',
          '¡Regalo de bienvenida: {1} {2}!',
          [d.regalo, widget.state.config.economy.coins],
        ),
      );
      d.regalo = 0;
    }
  }

  /// Si la hora del teléfono no coincide con la del servidor, no se juega
  /// hasta corregirla.
  Future<void> _comprobarHora() async {
    if (_horaMal) return;
    final bien = await RelojServidor.horaCorrecta(widget.state.client);
    if (bien || !mounted || _horaMal) return;
    _horaMal = true;
    await Navigator.of(context)
        .push(RutaServidor<void>(builder: (_) => const HoraIncorrectaScreen()));
    _horaMal = false;
  }

  /// Avisos con «abrir»: su ventana sale sola, una vez (después el aviso
  /// se cierra en el servidor; si trae regalo, cuando ya se cobró).
  Future<void> _guiasQueSeAbren() async {
    final ev = EventosServidor.instancia;
    for (final a in ev.anuncios.where((a) => a.abrir && a.tieneVentana)) {
      if (!mounted || !_avisosAbiertos.add(a.id)) continue;
      final cobrado = await _abrirVentana(a);
      if (a.regalo == null || cobrado) {
        await ev.cerrarAnuncio(widget.state.client, a.id);
      }
    }
  }

  /// La tarjeta: abre su ventana; si el regalo quedó cobrado, se cierra.
  Future<void> _verAviso(Anuncio a) async {
    final cobrado = await _abrirVentana(a);
    if (a.regalo != null && cobrado && !a.cobrado && mounted) {
      await EventosServidor.instancia.cerrarAnuncio(widget.state.client, a.id);
    }
  }

  /// Abre la ventana de un aviso: sus páginas o la guía que nombra, con el
  /// regalo si lo trae. Devuelve si el regalo quedó cobrado.
  Future<bool> _abrirVentana(Anuncio a) async {
    var pasos = a.pasos;
    final guia = a.guia;
    if (pasos.isEmpty && guia != null) {
      await Guias.cargar();
      pasos = Guias.guia(guia) ?? const [];
    }
    if (pasos.isEmpty) {
      pasos = [
        PasoGuia(
          titulo: a.titulo,
          texto: a.texto,
          textoNinos: null,
          imagenes: const [],
          gesto: 'celebrating',
          version: 1,
        ),
      ];
    }
    if (!mounted) return false;
    final conRegalo = a.regalo != null && !a.cobrado;
    var cobrado = a.cobrado;
    final accion = await mostrarGuia(
      context,
      pasos,
      regalo: conRegalo,
      cobrar: () async {
        final r = await EventosServidor.instancia.cobrarRegalo(
          widget.state.client,
          a.id,
        );
        if (r == null) return null;
        if (r['ok'] == true || r['reason'] == 'ya_cobrado') cobrado = true;
        if (r['ok'] != true) {
          return r['reason'] == 'ya_cobrado'
              ? Interfaz.t(
                  'home.avisos_servidor.este_regalo_ya_lo_recibiste',
                  'Este regalo ya lo recibiste.',
                )
              : Interfaz.t(
                  'home.avisos_servidor.este_regalo_ya_no_esta_disponible',
                  'Este regalo ya no está disponible.',
                );
        }
        widget.state.applyTotals(r);
        return _textoRegalo(
          Map<String, dynamic>.from(r['regalo'] as Map? ?? const {}),
        );
      },
    );
    if (accion != null && mounted) await _irA(accion);
    return cobrado;
  }

  /// «¡Recibiste 10 talentos y 1 lámpara!»
  String _textoRegalo(Map<String, dynamic> g) {
    String cosa(String clave, String uno, String varios) {
      final n = (g[clave] as num?)?.toInt() ?? 0;
      return n <= 0 ? '' : '$n ${n == 1 ? uno : varios}';
    }

    final partes = [
      cosa('talentos', 'talento', 'talentos'),
      cosa('espigas', 'espiga', 'espigas'),
      cosa(
        'lamparas',
        Interfaz.t('home.avisos_servidor.lampara', 'lámpara'),
        Interfaz.t('home.avisos_servidor.lamparas', 'lámparas'),
      ),
    ].where((p) => p.isNotEmpty).toList();
    if (partes.isEmpty) {
      return Interfaz.t('home.avisos_servidor.listo', '¡Listo!');
    }
    final lista = partes.length == 1
        ? partes.first
        : '${partes.sublist(0, partes.length - 1).join(', ')} y ${partes.last}';
    return Interfaz.f('home.avisos_servidor.recibiste', '¡Recibiste {1}!', [
      lista,
    ]);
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
            boton: !a.tieneVentana && a.regalo == null
                ? null
                : (a.regalo != null && !a.cobrado
                      ? Interfaz.t(
                          'home.avisos_servidor.recibir_regalo',
                          'Recibir regalo',
                        )
                      : Interfaz.t('home.avisos_servidor.ver', 'Ver')),
            onBoton: !a.tieneVentana && a.regalo == null
                ? null
                : () => unawaited(_verAviso(a)),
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
            boton: e.esMaraton
                ? Interfaz.t('home.avisos_servidor.ver_ranking', 'Ver ranking')
                : null,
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
    if (f.inHours >= 24) {
      return Interfaz.f('home.avisos_servidor.hasta_el', 'Hasta el {1}/{2}', [
        h.day,
        h.month,
      ]);
    }
    if (f.inHours >= 1) {
      return Interfaz.f(
        'home.avisos_servidor.termina_en_h',
        'Termina en {1} h',
        [f.inHours],
      );
    }
    return Interfaz.f(
      'home.avisos_servidor.termina_en_min',
      'Termina en {1} min',
      [f.inMinutes.clamp(1, 59)],
    );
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
                        id: 'home.avisos_servidor.boton',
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
              BotonServidor(
                id: 'home.avisos_servidor.cerrar',
                child: IconButton(
                  tooltip: Interfaz.t(
                    'home.avisos_servidor.cerrar_2',
                    'Cerrar',
                  ),
                  onPressed: onCerrar,
                  icon: Icon(Icons.close_rounded, color: e.texto),
                ),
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
