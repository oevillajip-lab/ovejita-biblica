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
        if (logro.premioNombre != null)
          '${Interfaz.t('achievements.achievements_screen.premio', 'Premio:')} ${logro.premioNombre}',
      ].join('\n'),
      // El premio que no son talentos se ve: ganado, su dibujo; mientras
      // falta, su silueta (engancha y no cuenta cuál es).
      picture: logro.premioImagen == null
          ? null
          : _PremioDibujo(logro: logro, playful: playful),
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

/// El premio de un logro (un accesorio, una prenda): el dibujo si ya lo ganó
/// y su silueta mientras falta. El dibujo vive en el contenido, así que se
/// cambia sin compilar; si todavía no está subido, no se dibuja nada.
class _PremioDibujo extends StatelessWidget {
  const _PremioDibujo({required this.logro, required this.playful});

  final Logro logro;
  final bool playful;

  @override
  Widget build(BuildContext context) {
    final dibujo = Image(
      image: Recursos.instance.imagen(logro.premioImagen!),
      width: 110,
      height: 110,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    if (logro.ganado) return dibujo;
    // Silueta: la forma se ve, el dibujo no.
    return ColorFiltered(
      colorFilter: ColorFilter.mode(
        playful ? PlayfulColors.outline : AppColors.textSecondary,
        BlendMode.srcIn,
      ),
      child: Opacity(opacity: 0.55, child: dibujo),
    );
  }
}

/// «×3» sobre una medalla: cuántos logros ganados comparten ese dibujo.
class _Cuantos extends StatelessWidget {
  const _Cuantos({required this.cuantos, required this.playful});

  final int cuantos;
  final bool playful;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: playful ? PlayfulColors.outline : AppColors.gold,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Colors.white, width: 2),
    ),
    child: Text(
      '×$cuantos',
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        color: Colors.white,
      ),
    ),
  );
}

/// Una medalla de la vitrina y cuántos logros ganados la comparten.
class _Monton {
  _Monton(this.grupo, this.medalla);

  final LogroGrupo grupo;
  final String medalla;
  final List<Logro> logros = [];

  int get cuantos => logros.length;
}

/// Los ganados, todos juntos arriba como en una vitrina.
///
/// Los logros no traen medalla propia: los de un mismo grupo comparten el
/// dibujo del grupo. Verlo repetido diez veces no dice nada, así que va una
/// sola medalla con «×N» y al tocarla se ven cuáles son.
class _Vitrina extends StatelessWidget {
  const _Vitrina({required this.ganados, required this.datos});

  final List<(LogroGrupo, Logro)> ganados;
  final _DatosLogro datos;

  /// Junta los ganados por el dibujo que les toca, en el orden en que venían.
  static List<_Monton> _juntarPorMedalla(List<(LogroGrupo, Logro)> ganados) {
    final montones = <String, _Monton>{};
    for (final (g, l) in ganados) {
      final medalla = l.medalla ?? g.medalla;
      (montones[medalla] ??= _Monton(g, medalla)).logros.add(l);
    }
    return montones.values.toList();
  }

  /// Una sola: su explicación. Varias: la lista de las ganadas.
  Future<void> _abrir(BuildContext context, _Monton m) async {
    if (m.cuantos == 1) return datos.explicar(context, m.logros.first);
    await showGameDialog(
      context,
      title: m.grupo.nombre,
      message: [for (final l in m.logros) '• ${l.nombre}'].join('\n'),
      confirmLabel: Interfaz.t(
        'achievements.achievements_screen.entendido',
        'Entendido',
      ),
    );
  }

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
              for (final m in _juntarPorMedalla(ganados))
                BotonServidor(
                  id: 'achievements.achievements_screen.vitrina',
                  child: GestureDetector(
                    onTap: () => unawaited(_abrir(context, m)),
                    child: Semantics(
                      button: true,
                      label: m.cuantos == 1
                          ? m.logros.first.nombre
                          : '${m.grupo.nombre} · ${m.cuantos}',
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          _Medalla(
                            logro: m.logros.first,
                            medallaGrupo: m.grupo.medalla,
                            tamano: tamano,
                            playful: datos.playful,
                          ),
                          // Repetir la misma medalla no dice nada: una sola
                          // con «×3».
                          if (m.cuantos > 1)
                            Positioned(
                              right: -4,
                              bottom: -4,
                              child: _Cuantos(
                                cuantos: m.cuantos,
                                playful: datos.playful,
                              ),
                            ),
                          if (m.logros.any((l) => datos.nuevos.contains(l.id)))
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

/// Un grupo de logros, plegable. Con 33 mundos, mostrarlos todos abiertos
/// deja un scroll interminable: así se ve el mundo en el que está el jugador
/// y los demás se abren tocándolos.
class _Seccion extends StatelessWidget {
  const _Seccion({
    required this.grupo,
    required this.logros,
    required this.abierta,
    required this.plegable,
    required this.onTocar,
    required this.hijo,
  });

  final LogroGrupo grupo;
  final List<Logro> logros;
  final bool abierta;
  final bool plegable;
  final VoidCallback onTocar;
  final Widget hijo;

  @override
  Widget build(BuildContext context) {
    final ganados = logros.where((l) => l.ganado).length;
    final completo = ganados == logros.length;
    final titulo = '${grupo.nombre} · $ganados/${logros.length}';
    if (!plegable) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SceneText(titulo, fontSize: 18),
          const SizedBox(height: 6),
          hijo,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: abierta,
          label: titulo,
          child: BotonServidor(
            id: 'achievements.seccion.plegar',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTocar,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: SceneText(titulo, fontSize: 18)),
                    const SizedBox(width: 8),
                    // Una palomita cuando el mundo está completo, y la
                    // flecha que dice si está abierto o cerrado.
                    if (completo)
                      const Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Icon(
                          Icons.check_circle,
                          size: 20,
                          color: Color(0xFF4CAF50),
                        ),
                      ),
                    AnimatedRotation(
                      turns: abierta ? 0.5 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: const Icon(Icons.expand_more, size: 24),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox(width: double.infinity),
          secondChild: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: hijo,
          ),
          crossFadeState: abierta
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 200),
          sizeCurve: Curves.easeOutCubic,
        ),
      ],
    );
  }
}
