// Rebaño: pantalla sin rebaño y con rebaño.
part of '../rebano_screen.dart';

extension _RebanoVistas on _RebanoScreenState {
  List<Widget> _sinRebano(DatosRebano d, bool guardada) {
    final e = EstiloDesafio.de(context);
    return [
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
              'Juntos suman más',
              style: e.nombre,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'En un rebaño se pueden desafiar aunque no sean amigos, y cada '
              'perla que gana un miembro suma para todo el rebaño. Así suben '
              'de rango y compiten en el ranking de rebaños. Hasta '
              '${d.maxMiembros} miembros.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: e.texto),
            ),
          ],
        ),
      ),
      if (d.invitaciones.isNotEmpty) ...[
        _titulo('Te invitaron'),
        for (final i in d.invitaciones)
          _Tarjeta(
            destacar: true,
            izquierda: EmblemaRebano(rango: d.rangos.de(i.rango), size: 48),
            titulo: i.nombre,
            detalle:
                'Te invita ${i.de} · ${i.miembros} '
                '${i.miembros == 1 ? 'miembro' : 'miembros'}',
            extra: PerlaCuenta(i.perlas, size: 20, color: e.texto),
            accion: guardada
                ? null
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _boton(
                        'Aceptar',
                        PlayfulColors.green,
                        () => _responder(i, true),
                      ),
                      const SizedBox(height: 6),
                      _boton(
                        'Rechazar',
                        PlayfulColors.red,
                        () => _responder(i, false),
                      ),
                    ],
                  ),
          ),
      ],
      if (!guardada) ...[
        const SizedBox(height: 16),
        AppButton(
          label: 'Crear un rebaño',
          color: PlayfulColors.green,
          onPressed: _crear,
        ),
        const SizedBox(height: 12),
        AppButton(
          label: 'Entrar con un código',
          color: PlayfulColors.blue,
          onPressed: _unirme,
        ),
      ],
    ];
  }

  /// Nombre, emblema, perlas y rango del rebaño.
  Widget _cabecera(DatosRebano d, Rebano r, bool guardada) {
    final e = EstiloDesafio.de(context);
    final rango = d.rangos.de(r.rango);
    final siguiente = d.rangos.siguiente(r.rango);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: e.tarjeta(destacar: true),
      child: Row(
        children: [
          EmblemaRebano(rango: rango, size: 84),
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
                      SobreBoton(cuenta: _sinLeer, onTap: _mensajes, size: 44),
                  ],
                ),
                Row(
                  children: [
                    PerlaCuenta(r.perlas, size: 30, color: e.texto),
                    if (r.puesto case final puesto?) ...[
                      const SizedBox(width: 10),
                      Text('Puesto $puesto', style: e.suave),
                    ],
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
                      ? '¡El rango más alto!'
                      : 'Faltan ${siguiente.desde - r.perlas} perlas para '
                            '${siguiente.nombre}',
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
    );
  }

  /// Cabecera y grilla de botones (sin scroll).
  Widget _grillaRebano(DatosRebano d, Rebano r) {
    final lleno = r.miembros.length >= d.maxMiembros;
    Future<void> ir(Widget pantalla) async {
      await Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => pantalla));
      if (mounted) await _recargar();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
      child: Column(
        children: [
          _cabecera(d, r, false),
          const SizedBox(height: 12),
          Expanded(
            child: GrillaBotones(
              pantalla: 'rebano',
              botones: [
                BotonGrilla(
                  id: 'reto',
                  titulo: 'Reto de lectura',
                  icono: Icons.menu_book_rounded,
                  onTap: () => ir(const RetoPantalla()),
                ),
                BotonGrilla(
                  id: 'competencia',
                  titulo: 'Competencia',
                  icono: Icons.emoji_events_outlined,
                  onTap: () => ir(const CompetenciaPantalla()),
                ),
                BotonGrilla(
                  id: 'liga',
                  titulo: 'Liga de Sabiduría',
                  icono: Icons.auto_awesome,
                  onTap: () => ir(const LigaSabiduriaScreen()),
                ),
                BotonGrilla(
                  id: 'mensajes',
                  titulo: 'Mensajes',
                  icono: Icons.mail_outline,
                  aviso: _sinLeer,
                  onTap: _mensajes,
                ),
                BotonGrilla(
                  id: 'miembros',
                  titulo: 'Miembros',
                  icono: Icons.groups_outlined,
                  aviso: r.solicitudes.length,
                  onTap: () => ir(const RebanoScreen(miembros: true)),
                ),
                BotonGrilla(
                  id: 'invitar',
                  titulo: 'Invitar',
                  icono: Icons.person_add_alt_1_outlined,
                  onTap: lleno ? null : _invitar,
                ),
                BotonGrilla(
                  id: 'codigo',
                  titulo: 'Código #${r.codigo}',
                  icono: Icons.copy_rounded,
                  onTap: () async {
                    await Clipboard.setData(
                      ClipboardData(text: '#${r.codigo}'),
                    );
                    if (mounted) {
                      showGameToast(context, 'Código copiado: #${r.codigo}');
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _conRebano(DatosRebano d, Rebano r, bool guardada) {
    final e = EstiloDesafio.de(context);
    final lleno = r.miembros.length >= d.maxMiembros;
    return [
      _cabecera(d, r, guardada),
      const SizedBox(height: 10),
      _Tarjeta(
        titulo: '#${r.codigo}',
        detalle: 'Código del rebaño: pásalo para que entren',
        accion: _boton('Copiar', PlayfulColors.blue, () async {
          await Clipboard.setData(ClipboardData(text: '#${r.codigo}'));
          if (mounted) showGameToast(context, 'Código copiado: #${r.codigo}');
        }),
      ),
      if (!guardada && !lleno) ...[
        const SizedBox(height: 4),
        AppButton(
          label: 'Invitar amigos',
          color: PlayfulColors.green,
          onPressed: _invitar,
        ),
      ],
      if (r.solicitudes.isNotEmpty && !guardada) ...[
        _titulo('Quieren entrar'),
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
                        'Aceptar',
                        PlayfulColors.green,
                        () => _responderPedido(s, true),
                      ),
                      const SizedBox(height: 6),
                      _boton(
                        'Rechazar',
                        PlayfulColors.red,
                        () => _responderPedido(s, false),
                      ),
                    ],
                  ),
          ),
      ],
      _titulo('Miembros ${r.miembros.length}/${d.maxMiembros}'),
      for (final (i, m) in r.miembros.indexed)
        _Tarjeta(
          destacar: m.esYo,
          izquierda: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 28, child: SceneText('${i + 1}', fontSize: 18)),
              GestureDetector(
                onTap: () => _perfil(r, m),
                child: PlayerAvatar(
                  characterId: m.personaje,
                  colorId: m.color,
                  size: 44,
                ),
              ),
            ],
          ),
          titulo: m.esYo ? '${m.nombre} (tú)' : m.nombre,
          detalle: [
            if (m.esDueno) 'Pastor',
            if (m.online) 'En línea',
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
                        _desafiosCon[m.pid]?.etiqueta ?? 'Desafiar',
                        PlayfulColors.orange,
                        _desafiosCon.containsKey(m.pid)
                            ? null
                            : () => _desafiar(m),
                      ),
                    if (r.soyDueno) ...[
                      const SizedBox(height: 6),
                      _boton(
                        'Opciones',
                        PlayfulColors.purple,
                        () => _opciones(m),
                      ),
                    ],
                  ],
                ),
        ),
      if (!guardada) ...[
        const SizedBox(height: 14),
        AppButton(
          label: 'Salir del rebaño',
          color: PlayfulColors.red,
          compact: true,
          onPressed: () => _salir(r),
        ),
      ],
    ];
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

  Widget _boton(String texto, Color color, VoidCallback? onTap) => SizedBox(
    width: 110,
    child: AppButton(
      label: texto,
      color: color,
      compact: true,
      onPressed: onTap,
    ),
  );
}
