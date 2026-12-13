part of '../achievements_screen.dart';

/// Tarjetas una debajo de otra: medalla, nombre, cuánto lleva y, si falta,
/// «¡A jugar!» para ir a lograrlo.
class _Lista extends StatelessWidget {
  const _Lista({
    required this.logros,
    required this.grupo,
    required this.datos,
  });

  final List<Logro> logros;
  final LogroGrupo grupo;
  final _DatosLogro datos;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final l in logros)
        Padding(
          key: datos.llaveDe(l),
          padding: const EdgeInsets.only(bottom: 8),
          child: _Tarjeta(logro: l, grupo: grupo, datos: datos),
        ),
    ],
  );
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.logro,
    required this.grupo,
    required this.datos,
  });

  final Logro logro;
  final LogroGrupo grupo;
  final _DatosLogro datos;

  @override
  Widget build(BuildContext context) {
    final destino = datos.jugar(logro);
    final tamano = (datos.pantalla.tamano * 0.75).clamp(40.0, 96.0);
    return BotonServidor(
      id: 'achievements.achievements_screen.tarjeta',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => unawaited(
          datos.explicar(context, logro, medallaGrupo: grupo.medalla),
        ),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: logro.ganado ? 0.95 : 0.85),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: datos.playful ? PlayfulColors.outline : AppColors.goldSoft,
              width: datos.playful ? 2.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  _Medalla(
                    logro: logro,
                    medallaGrupo: grupo.medalla,
                    tamano: tamano,
                    playful: datos.playful,
                  ),
                  if (datos.nuevos.contains(logro.id))
                    const Positioned(right: -8, top: -6, child: MarcaNuevo()),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextoUnaLinea(
                      logro.nombre,
                      estilo: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (logro.texto.isNotEmpty)
                      Text(
                        logro.texto,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    const SizedBox(height: 6),
                    if (logro.ganado)
                      TextoUnaLinea(
                        Interfaz.t(
                          'achievements.achievements_screen.ya_lo_ganaste',
                          '¡Ya lo ganaste!',
                        ),
                        estilo: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: PlayfulColors.green,
                        ),
                      )
                    else
                      _Avance(logro: logro),
                  ],
                ),
              ),
              if (destino != null) ...[
                const SizedBox(width: 8),
                AppButton(
                  id: 'achievements.achievements_screen.jugar',
                  label: Interfaz.t(
                    'achievements.achievements_screen.a_jugar',
                    '¡A jugar!',
                  ),
                  compact: true,
                  onPressed: () => unawaited(Destinos.ir(destino)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Barrita de cuánto lleva, con los números.
class _Avance extends StatelessWidget {
  const _Avance({required this.logro});

  final Logro logro;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: logro.avance,
            minHeight: 10,
            backgroundColor: const Color(0xFFE9E6E0),
            color: PlayfulColors.orange,
          ),
        ),
      ),
      const SizedBox(width: 8),
      Text(
        '${logro.valor.clamp(0, logro.meta)}/${logro.meta}',
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    ],
  );
}

/// Medallas en columnas, con nombre y cuánto lleva.
class _Grilla extends StatelessWidget {
  const _Grilla({
    required this.logros,
    required this.grupo,
    required this.datos,
  });

  final List<Logro> logros;
  final LogroGrupo grupo;
  final _DatosLogro datos;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columnas = datos.pantalla.columnas;
      const separacion = 10.0;
      final ancho = (box.maxWidth - separacion * (columnas - 1)) / columnas;
      final tamano = datos.pantalla.tamano.clamp(36.0, ancho - 8);
      return Wrap(
        spacing: separacion,
        runSpacing: 12,
        children: [
          for (final l in logros)
            SizedBox(
              key: datos.llaveDe(l),
              width: ancho,
              child: BotonServidor(
                id: 'achievements.achievements_screen.celda',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => unawaited(
                    datos.explicar(context, l, medallaGrupo: grupo.medalla),
                  ),
                  child: Column(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          _Medalla(
                            logro: l,
                            medallaGrupo: grupo.medalla,
                            tamano: tamano,
                            playful: datos.playful,
                          ),
                          if (datos.nuevos.contains(l.id))
                            const Positioned(
                              right: -8,
                              top: -6,
                              child: MarcaNuevo(),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      TextoUnaLinea(
                        l.nombre,
                        estilo: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (!l.ganado) _Avance(logro: l),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
