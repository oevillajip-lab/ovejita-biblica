// Reto del rebaño: las tarjetas de semillas, reto del día y reto de lectura.
part of '../reto_seccion.dart';

extension _Tarjetas on _RetoSeccionState {
  Widget _semillas(EstiloDesafio e, SemillasRebano s) {
    final miembros = [...s.miembros]
      ..sort(
        (a, b) => ((b['mes'] as num?) ?? 0).compareTo((a['mes'] as num?) ?? 0),
      );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: e.tarjeta(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TituloBrillante(
                nombre: s.tituloNombre,
                color: s.tituloColor,
                icono: s.tituloIcono,
                tamano: 18,
              ),
              const Spacer(),
              BotonServidor(
                id: 'reto.tarjetas.liga_de_sabiduria',
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    RutaServidor<void>(
                      builder: (_) => const LigaSabiduriaScreen(),
                    ),
                  ),
                  child: Text(
                    Interfaz.t(
                      'reto.tarjetas.liga_de_sabiduria_2',
                      'Liga de Sabiduría',
                    ),
                  ),
                ),
              ),
            ],
          ),
          Text(
            '${s.mes} semillas este mes · ${s.total} en total',
            style: e.suave,
          ),
          const SizedBox(height: 6),
          for (final m in miembros.take(5))
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${m['nombre']}${m['es_yo'] == true ? ' (tú)' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: m['es_yo'] == true
                          ? FontWeight.w900
                          : FontWeight.w600,
                      color: e.texto,
                    ),
                  ),
                ),
                SemillaCuenta(
                  ((m['mes'] as num?) ?? 0).toInt(),
                  color: e.texto,
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _retoDia(EstiloDesafio e, RetoDia d, bool pastor) => Container(
    padding: const EdgeInsets.all(14),
    decoration: e.tarjeta(destacar: !d.hecho),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Interfaz.t('reto.tarjetas.reto_del_dia', 'Reto del día'),
                    style: e.nombre,
                  ),
                  Text(
                    '${_nombre(d.ref)} · ${d.segundos} s · +${d.semillas} semillas',
                    style: e.suave,
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 110,
              child: AppButton(
                id: 'reto.tarjetas.boton',
                label: d.hecho ? '¡Hecho!' : 'Leer',
                color: PlayfulColors.green,
                compact: true,
                onPressed: d.hecho ? null : () => _leer(d.ref, tipo: 'dia'),
              ),
            ),
          ],
        ),
        if (pastor)
          Align(
            alignment: Alignment.centerLeft,
            child: BotonServidor(
              id: 'reto.tarjetas.elegir_el_pasaje_de_hoy',
              child: TextButton(
                onPressed: _elegirPasaje,
                child: Text(
                  Interfaz.t(
                    'reto.tarjetas.elegir_el_pasaje_de_hoy_2',
                    'Elegir el pasaje de hoy',
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _reto(EstiloDesafio e, DatosReto d) {
    final r = d.reto;
    if (r == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: e.tarjeta(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              Interfaz.t('reto.tarjetas.reto_de_lectura', 'Reto de lectura'),
              style: e.nombre,
            ),
            const SizedBox(height: 4),
            Text(
              d.puedeCrear
                  ? 'Elige capítulos y días: tu rebaño lee, gana semillas y al '
                        'final hay un examen.'
                  : d.soyPastor && d.proximoDesde != null
                  ? 'Podrás crear el próximo reto ${faltaPara(d.proximoDesde!)}.'
                  : 'Cuando el pastor cree un reto, aparece aquí.',
              style: e.suave,
            ),
            if (d.puedeCrear) ...[
              const SizedBox(height: 10),
              AppButton(
                id: 'reto.tarjetas.crear_reto_de_lectura',
                label: Interfaz.t(
                  'reto.tarjetas.crear_reto_de_lectura_2',
                  'Crear reto de lectura',
                ),
                color: PlayfulColors.orange,
                onPressed: () async {
                  await Navigator.of(context).push(
                    RutaServidor<void>(
                      builder: (_) => CrearRetoScreen(
                        diasMin: d.diasMin,
                        diasMax: d.diasMax,
                      ),
                    ),
                  );
                  _recargar();
                },
              ),
            ],
          ],
        ),
      );
    }
    final total = r.capitulos.length;
    final mios = r.misLeidos.length;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: e.tarjeta(destacar: r.estado != 'cerrado'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            Interfaz.t('reto.tarjetas.reto_de_lectura_2', 'Reto de lectura'),
            style: e.nombre,
          ),
          Text(switch (r.estado) {
            'lectura' => '$total capítulos · termina ${faltaPara(r.hasta)}',
            'examen' => 'Examen final · cierra ${faltaPara(r.examenHasta)}',
            _ =>
              r.ganador == null
                  ? 'Terminó el reto.'
                  : '¡Terminó! Ganó ${r.ganador}.',
          }, style: e.suave),
          if (r.unido) ...[
            const SizedBox(height: 8),
            Text('Tu lectura: $mios de $total', style: e.suave),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : mios / total,
                minHeight: 10,
                backgroundColor: AppColors.apagado,
                color: e.acento,
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (r.estado == 'lectura' && !r.unido)
            AppButton(
              id: 'reto.tarjetas.unirme_al_reto',
              label: Interfaz.t(
                'reto.tarjetas.unirme_al_reto_2',
                'Unirme al reto',
              ),
              color: PlayfulColors.green,
              onPressed: () =>
                  _accion(() => _repo.unirse(r.id), 'No se pudo unir.'),
            )
          else if (r.estado == 'lectura')
            AppButton(
              id: 'reto.tarjetas.boton_2',
              label: mios >= total ? '¡Leíste todo!' : 'Leer un capítulo',
              color: PlayfulColors.green,
              onPressed: mios >= total ? null : () => _elegirCapitulo(r),
            )
          else if (r.estado == 'examen' &&
              r.unido &&
              !r.examenHecho &&
              r.preguntas > 0)
            AppButton(
              id: 'reto.tarjetas.hacer_el_examen',
              label: Interfaz.t(
                'reto.tarjetas.hacer_el_examen_2',
                'Hacer el examen',
              ),
              color: PlayfulColors.orange,
              onPressed: () async {
                await Navigator.of(context).push(
                  RutaServidor<void>(
                    builder: (_) => RetoExamenScreen(retoId: r.id),
                  ),
                );
                _recargar();
              },
            ),
          const SizedBox(height: 8),
          for (final p in r.participantes)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${p.nombre}${p.esYo ? ' (tú)' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: e.texto,
                          ),
                        ),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: total == 0 ? 0 : p.leidos / total,
                            minHeight: 6,
                            backgroundColor: AppColors.apagado,
                            color: e.acento,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    r.estado == 'lectura'
                        ? '${p.leidos}/$total'
                        : '${p.leidos} · ${p.aciertos}✓',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: e.texto,
                    ),
                  ),
                  if (r.estado == 'lectura' && r.unido && !p.esYo)
                    BotonServidor(
                      id: 'reto.tarjetas.waving_hand',
                      child: IconButton(
                        tooltip: p.toqueHoy
                            ? 'Ya le mandaste ánimo hoy'
                            : 'Ánimo',
                        onPressed: p.toqueHoy
                            ? null
                            : () => _toque(p, d.toques),
                        icon: Icon(
                          Icons.waving_hand,
                          color: p.toqueHoy
                              ? AppColors.textSecondary
                              : PlayfulColors.orange,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (d.soyPastor && r.estado == 'lectura')
            Row(
              children: [
                Expanded(
                  child: BotonServidor(
                    id: 'reto.tarjetas.cambiar_dias',
                    child: TextButton(
                      onPressed: () => _cambiarDias(r, d),
                      child: Text(
                        Interfaz.t(
                          'reto.tarjetas.cambiar_dias_2',
                          'Cambiar días',
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: BotonServidor(
                    id: 'reto.tarjetas.cancelar_reto',
                    child: TextButton(
                      onPressed: () => _cancelar(r),
                      child: Text(
                        Interfaz.t(
                          'reto.tarjetas.cancelar_reto_2',
                          'Cancelar reto',
                        ),
                        style: TextStyle(color: AppColors.error),
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
