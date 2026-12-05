part of '../achievements_screen.dart';

/// Lo que comparten todas las vistas de los logros.
class _DatosLogro {
  const _DatosLogro({
    required this.pantalla,
    required this.playful,
    required this.currency,
    required this.nuevos,
    required this.actual,
    required this.llave,
  });

  final LogrosPantalla pantalla;
  final bool playful;
  final String currency;

  /// Ids que el servidor acaba de dar al abrir.
  final List<String> nuevos;

  /// El primer logro que falta: hasta ahí baja la pantalla al entrar.
  final String? actual;
  final GlobalKey llave;

  /// La llave para bajar hasta [l] (solo el actual la lleva).
  Key? llaveDe(Logro l) => l.id == actual ? llave : null;

  /// A dónde lleva «¡A jugar!» para [l] (null: ya lo ganó o no hay botón).
  String? jugar(Logro l) =>
      l.ganado || !pantalla.botonJugar ? null : pantalla.accionDe(l);

  /// Tocar un logro explica qué hay que hacer y qué se gana; si falta,
  /// ofrece ir a lograrlo.
  Future<void> explicar(BuildContext context, Logro logro) async {
    final lleva = logro.valor.clamp(0, logro.meta);
    final destino = jugar(logro);
    final ir = await showGameDialog(
      context,
      title: logro.nombre,
      message: [
        if (logro.texto.isNotEmpty) logro.texto,
        logro.ganado
            ? Interfaz.t(
                'achievements.achievements_screen.ya_lo_ganaste',
                '¡Ya lo ganaste!',
              )
            : '${Interfaz.t('achievements.achievements_screen.llevas', 'Llevas')} $lleva / ${logro.meta}',
        if (logro.premio > 0)
          '${Interfaz.t('achievements.achievements_screen.premio', 'Premio:')} ${logro.premio} $currency',
      ].join('\n'),
      confirmLabel: destino != null
          ? Interfaz.t('achievements.achievements_screen.a_jugar', '¡A jugar!')
          : Interfaz.t(
              'achievements.achievements_screen.entendido',
              'Entendido',
            ),
      cancelLabel: destino != null
          ? Interfaz.t('achievements.achievements_screen.cerrar', 'Cerrar')
          : null,
    );
    if (ir && destino != null) await IrA.ir(destino);
  }
}

/// La medalla de un logro: la suya, la de su grupo o una estrella; gris si
/// todavía falta.
class _Medalla extends StatelessWidget {
  const _Medalla({
    required this.logro,
    required this.medallaGrupo,
    required this.tamano,
    required this.playful,
  });

  final Logro logro;
  final String medallaGrupo;
  final double tamano;
  final bool playful;

  @override
  Widget build(BuildContext context) {
    final reached = logro.ganado;
    final outline = playful ? PlayfulColors.outline : AppColors.gold;
    // Sin imagen (todavía no se subió la medalla): estrella de siempre.
    Widget estrella() => Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: reached
            ? (playful ? PlayfulColors.yellow : Colors.white)
            : const Color(0xFFE9E6E0),
        border: Border.all(
          color: reached ? outline : const Color(0xFFBDB8AF),
          width: playful ? 3 : 1.4,
        ),
      ),
      child: Icon(
        reached ? Icons.star_rounded : Icons.lock_outline_rounded,
        size: tamano * 0.55,
        color: reached
            ? (playful ? Colors.white : AppColors.gold)
            : const Color(0xFF9E998F),
      ),
    );
    Widget imagen = Image(
      image: Recursos.instance.imagen(logro.medalla ?? medallaGrupo),
      width: tamano,
      height: tamano,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => estrella(),
    );
    if (!reached) {
      imagen = Opacity(
        opacity: 0.55,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            0.33, 0.33, 0.33, 0, 0, //
            0.33, 0.33, 0.33, 0, 0, //
            0.33, 0.33, 0.33, 0, 0, //
            0, 0, 0, 1, 0,
          ]),
          child: imagen,
        ),
      );
    }
    return SizedBox.square(dimension: tamano, child: imagen);
  }
}

/// Cartelito «¡Nuevo!» sobre un logro recién ganado.
class _Nuevo extends StatelessWidget {
  const _Nuevo();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: PlayfulColors.orange,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      Interfaz.t('achievements.achievements_screen.nuevo', '¡Nuevo!'),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: Colors.white,
      ),
    ),
  );
}

/// Los ganados, todos juntos arriba como en una vitrina.
class _Vitrina extends StatelessWidget {
  const _Vitrina({required this.ganados, required this.datos});

  final List<(LogroGrupo, Logro)> ganados;
  final _DatosLogro datos;

  @override
  Widget build(BuildContext context) {
    final tamano = (datos.pantalla.tamano * 0.7).clamp(36.0, 90.0);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: datos.playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: datos.playful ? 3 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextoUnaLinea(
            '${Interfaz.t('achievements.achievements_screen.ya_ganaste', 'Ya ganaste')} · ${ganados.length}',
            estilo: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final (g, l) in ganados)
                BotonServidor(
                  id: 'achievements.achievements_screen.vitrina',
                  child: GestureDetector(
                    onTap: () => unawaited(datos.explicar(context, l)),
                    child: Semantics(
                      button: true,
                      label: l.nombre,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          _Medalla(
                            logro: l,
                            medallaGrupo: g.medalla,
                            tamano: tamano,
                            playful: datos.playful,
                          ),
                          if (datos.nuevos.contains(l.id))
                            const Positioned(
                              right: -6,
                              top: -6,
                              child: _Nuevo(),
                            ),
                        ],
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

class _Summary extends StatelessWidget {
  const _Summary({required this.items, required this.playful});

  final List<(String, String)> items;
  final bool playful;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: playful ? PlayfulColors.outline : AppColors.goldSoft,
        width: playful ? 3 : 1,
      ),
    ),
    child: Row(
      children: [
        for (final (value, label) in items)
          Expanded(
            child: Column(
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: AppColors.gold,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
