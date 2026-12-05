// Rebaño: pantalla sin rebaño y con rebaño.
part of '../rebano_screen.dart';

extension _RebanoVistas on _RebanoScreenState {
  List<Widget> _sinRebano(DatosRebano d, bool guardada) {
    final e = EstiloDesafio.de(context);
    // Cada parte con su nombre: el servidor puede cambiarles el orden,
    // ocultarlas o poner los botones en grilla (pantallas.RebanoScreen).
    return seccionesServidor(
      'RebanoScreen',
      [
        (
          'invitaciones',
          [
            // Lo primero: las invitaciones, con sus botones a la vista (al tocar
            // la notificación se llega directo acá).
            if (d.invitaciones.isNotEmpty) ...[
              _titulo(Interfaz.t('rebano.vistas.te_invitaron', 'Te invitaron')),
              for (final i in d.invitaciones)
                _Tarjeta(
                  destacar: true,
                  izquierda: EmblemaRebano(
                    rango: d.rangos.de(i.rango),
                    size: 48,
                  ),
                  titulo: i.nombre,
                  detalle: Interfaz.f(
                    'rebano.vistas.te_invita',
                    'Te invita {1} · {2} {3}',
                    [
                      i.de,
                      i.miembros,
                      i.miembros == 1 ? 'miembro' : 'miembros',
                    ],
                  ),
                  extra: PerlaCuenta(i.perlas, size: 20, color: e.texto),
                  accion: guardada
                      ? null
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _boton(
                              'rebano.vistas.aceptar',
                              Interfaz.t('rebano.vistas.aceptar', 'Aceptar'),
                              PlayfulColors.green,
                              () => _responder(i, true),
                            ),
                            const SizedBox(height: 6),
                            _boton(
                              'rebano.vistas.rechazar',
                              Interfaz.t('rebano.vistas.rechazar', 'Rechazar'),
                              PlayfulColors.red,
                              () => _responder(i, false),
                            ),
                          ],
                        ),
                ),
            ],
          ],
        ),
        (
          'presentacion',
          [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: e.tarjeta(),
              child: Column(
                children: [
                  SizedBox(
                    height: 90,
                    child: EmblemaRebano(rango: d.rangos.de(1), size: 90),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    Interfaz.t(
                      'rebano.vistas.juntos_suman_mas',
                      'Juntos suman más',
                    ),
                    style: e.nombre,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    Interfaz.f(
                      'rebano.vistas.en_un_rebano_se_pueden_desafiar',
                      'En un rebaño se pueden desafiar aunque no sean amigos, y cada perla que gana un miembro suma para todo el rebaño. Así suben de rango y compiten en el ranking de rebaños. Hasta {1} miembros.',
                      [d.maxMiembros],
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, color: e.texto),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
        (
          'crear',
          [
            if (!guardada)
              AppButton(
                id: 'rebano.vistas.crear_un_rebano',
                label: Interfaz.t(
                  'rebano.vistas.crear_un_rebano_2',
                  'Crear un rebaño',
                ),
                color: PlayfulColors.green,
                onPressed: _crear,
              ),
          ],
        ),
        (
          'entrar_con_codigo',
          [
            if (!guardada)
              AppButton(
                id: 'rebano.vistas.entrar_con_un_codigo',
                label: Interfaz.t(
                  'rebano.vistas.entrar_con_un_codigo_2',
                  'Entrar con un código',
                ),
                color: PlayfulColors.blue,
                onPressed: _unirme,
              ),
          ],
        ),
        (
          'ranking',
          [
            AppButton(
              id: 'rebano.vistas.ranking_rebanos',
              label: Interfaz.t(
                'rebano.vistas.ranking_rebanos_texto',
                'Ranking de rebaños',
              ),
              color: PlayfulColors.yellow,
              onPressed: _rankingRebanos,
            ),
          ],
        ),
      ],
      botones: const {'crear', 'entrar_con_codigo', 'ranking'},
    );
  }

  Widget _conRebano(DatosRebano d, Rebano r, bool guardada) {
    final e = EstiloDesafio.de(context);
    final rango = d.rangos.de(r.rango);
    final siguiente = d.rangos.siguiente(r.rango);
    final lleno = r.miembros.length >= d.maxMiembros;
    // Todo en una pantalla (docs/diseno.md): arriba el rebaño y sus
    // botones; abajo, en pestañas, los retos o los miembros (se mueven solo
    // dentro de su recuadro).
    // Si alguien pidió entrar, el pastor ve primero los pedidos.
    final verMiembros =
        _verMiembros || guardada || (_abrirPedidos && r.solicitudes.isNotEmpty);
    final contenido = verMiembros
        ? <Widget>[
            if (r.solicitudes.isNotEmpty && !guardada) ...[
              _titulo(
                Interfaz.t('rebano.vistas.quieren_entrar', 'Quieren entrar'),
              ),
              for (final s in r.solicitudes)
                _Tarjeta(
                  destacar: true,
                  izquierda: PlayerAvatar(
                    characterId: s.personaje,
                    colorId: s.color,
                    size: 44,
                  ),
                  titulo: s.nombre,
                  detalle: '',
                  extra: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Insignia(Liga.dePerlas(s.perlas), size: 24),
                      const SizedBox(width: 6),
                      PerlaCuenta(s.perlas, size: 18, color: e.texto),
                    ],
                  ),
                  accion: lleno
                      ? null
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _boton(
                              'rebano.vistas.aceptar_2',
                              Interfaz.t('rebano.vistas.aceptar_2', 'Aceptar'),
                              PlayfulColors.green,
                              () => _responderPedido(s, true),
                            ),
                            const SizedBox(height: 6),
                            _boton(
                              'rebano.vistas.rechazar_2',
                              Interfaz.t(
                                'rebano.vistas.rechazar_2',
                                'Rechazar',
                              ),
                              PlayfulColors.red,
                              () => _responderPedido(s, false),
                            ),
                          ],
                        ),
                ),
            ],
            _titulo(
              Interfaz.f('rebano.vistas.miembros', 'Miembros {1}/{2}', [
                r.miembros.length,
                d.maxMiembros,
              ]),
            ),
            for (final (i, m) in r.miembros.indexed)
              _Tarjeta(
                destacar: m.esYo,
                izquierda: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 28,
                      child: SceneText('${i + 1}', fontSize: 18),
                    ),
                    BotonServidor(
                      id: 'rebano.vistas.toque_toque',
                      child: GestureDetector(
                        onTap: () => _perfil(r, m),
                        child: PlayerAvatar(
                          characterId: m.personaje,
                          colorId: m.color,
                          size: 44,
                        ),
                      ),
                    ),
                  ],
                ),
                titulo: m.esYo
                    ? Interfaz.f('rebano.vistas.tu', '{1} (tú)', [m.nombre])
                    : m.nombre,
                detalle: [
                  if (m.esDueno) Interfaz.t('rebano.vistas.pastor', 'Pastor'),
                  if (m.online)
                    Interfaz.t('rebano.vistas.en_linea', 'En línea'),
                ].join(' · '),
                extra: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Insignia(Liga.dePerlas(m.perlasLiga), size: 24),
                    const SizedBox(width: 6),
                    PerlaCuenta(m.perlas, size: 20, color: e.texto),
                  ],
                ),
                accion: guardada || m.esYo
                    ? null
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_desafiosCon[m.pid]?.revancha case final juego?)
                            BotonRevancha(
                              hasta: _desafiosCon[m.pid]?.libre,
                              onTap: () => _revancha(m, juego),
                              ancho: 110,
                            )
                          else
                            _boton(
                              'rebano.vistas.desafiar_miembro',
                              _desafiosCon[m.pid]?.etiqueta ??
                                  Interfaz.t(
                                    'rebano.vistas.desafiar',
                                    'Desafiar',
                                  ),
                              PlayfulColors.orange,
                              _desafiosCon.containsKey(m.pid)
                                  ? null
                                  : () => _desafiar(m),
                            ),
                          if (r.soyDueno) ...[
                            const SizedBox(height: 6),
                            _boton(
                              'rebano.vistas.opciones',
                              Interfaz.t('rebano.vistas.opciones', 'Opciones'),
                              PlayfulColors.purple,
                              () => _opciones(m),
                            ),
                          ],
                        ],
                      ),
              ),
          ]
        : <Widget>[
            if (_pendiente.tareasRebano && !guardada) _ParaHacer(p: _pendiente),
            const RetoSeccion(),
            const CompetenciaTarjeta(),
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: e.tarjeta(destacar: true),
          child: Row(
            children: [
              // Tocar el emblema explica cómo sube el rebaño.
              BotonServidor(
                id: 'rebano.vistas.toque_emblema',
                child: GestureDetector(
                  onTap: () => mostrarEscaleraRebano(context, perlas: r.perlas),
                  child: EmblemaRebano(rango: rango, size: 64),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            r.nombre,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: e.nombre,
                          ),
                        ),
                        if (!guardada)
                          _Engranaje(onTap: () => _ajustes(r, d.rangos)),
                      ],
                    ),
                    _CodigoRebano(
                      codigo: r.codigo,
                      color: e.texto,
                      onCopiar: () => _copiarCodigo(r),
                    ),
                    Row(
                      children: [
                        PerlaCuenta(r.perlas, size: 30, color: e.texto),
                        const SizedBox(width: 10),
                        // Tocar el puesto abre el ranking de rebaños.
                        BotonServidor(
                          id: 'rebano.vistas.toque_ranking',
                          child: GestureDetector(
                            onTap: _rankingRebanos,
                            child: Text(
                              r.puesto == null
                                  ? Interfaz.t(
                                      'rebano.vistas.ver_ranking',
                                      'Ver ranking',
                                    )
                                  : '${Interfaz.t('rebano.vistas.puesto', 'Puesto')} ${r.puesto} ›',
                              style: e.suave.copyWith(
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: d.rangos.progreso(r.rango, r.perlas),
                        minHeight: 10,
                        backgroundColor: AppColors.apagado,
                        color: e.acento,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      siguiente == null
                          ? Interfaz.t(
                              'rebano.vistas.el_rango_mas_alto',
                              '¡El rango más alto!',
                            )
                          : r.perlas < siguiente.desde
                          ? Interfaz.f(
                              'rebano.vistas.faltan_perlas_para',
                              'Faltan {1} perlas para {2}',
                              [siguiente.desde - r.perlas, siguiente.nombre],
                            )
                          : Interfaz.f(
                              'rebano.vistas.pide_miembros_activos',
                              '{1} pide {2} miembros activos',
                              [siguiente.nombre, siguiente.miembros],
                            ),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: e.texto,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!guardada) ...[
          const SizedBox(height: 10),
          FilaBotones(
            alto: 70,
            botones: [
              BotonFila(
                titulo: Interfaz.t('rebano.vistas.mensajes', 'Mensajes'),
                icono: Icons.mail_rounded,
                color: PlayfulColors.blue,
                globo: _sinLeer,
                alTocar: _mensajes,
              ),
              if (!lleno)
                BotonFila(
                  titulo: Interfaz.t('rebano.vistas.invitar', 'Invitar'),
                  icono: Icons.person_add_alt_1_rounded,
                  color: PlayfulColors.green,
                  alTocar: _invitar,
                ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        if (!guardada)
          _Pestanas(
            izquierda: Interfaz.t('rebano.vistas.retos', 'Retos'),
            derecha: Interfaz.f(
              'rebano.vistas.miembros_2',
              'Miembros {1}/{2}',
              [r.miembros.length, d.maxMiembros],
            ),
            globoDerecha: r.solicitudes.length,
            derechaElegida: verMiembros,
            onCambio: (v) => _redibujar(() {
              _verMiembros = v;
              _abrirPedidos = false;
            }),
          ),
        const SizedBox(height: 8),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _recargar,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: contenido,
            ),
          ),
        ),
      ],
    );
  }

  Widget _titulo(String texto) {
    final playful = AppStyleData.of(context).isPlayful;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: SceneText(
        playful ? texto.toUpperCase() : texto,
        fontSize: playful ? 18 : 17,
        letterSpacing: playful ? 1 : 0.3,
        textAlign: playful ? TextAlign.center : TextAlign.start,
      ),
    );
  }

  Widget _boton(String id, String texto, Color color, VoidCallback? onTap) =>
      SizedBox(
        width: 110,
        child: AppButton(
          id: id,
          label: texto,
          color: color,
          compact: true,
          onPressed: onTap,
        ),
      );
}

/// Dos pestañas: la elegida en color, la otra blanca.
class _Pestanas extends StatelessWidget {
  const _Pestanas({
    required this.izquierda,
    required this.derecha,
    required this.derechaElegida,
    required this.onCambio,
    this.globoDerecha = 0,
  });

  final String izquierda;
  final String derecha;
  final bool derechaElegida;
  final ValueChanged<bool> onCambio;
  final int globoDerecha;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    Widget pestana(String texto, bool valor, int globo) {
      final elegida = derechaElegida == valor;
      return Expanded(
        child: BotonServidor(
          id: 'rebano.vistas.toque_toque_2',
          child: GestureDetector(
            onTap: () => onCambio(valor),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: elegida
                    ? (playful ? PlayfulColors.blue : AppColors.gold)
                    : Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: TextoUnaLinea(
                      texto,
                      estilo: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: elegida ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (globo > 0) ...[const SizedBox(width: 6), Globo(globo)],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 2.5 : 1,
        ),
      ),
      child: Row(
        children: [
          pestana(izquierda, false, 0),
          pestana(derecha, true, globoDerecha),
        ],
      ),
    );
  }
}
